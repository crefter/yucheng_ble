//
//  YuchengCore.swift
//  Pods
//
//  Created by Maxim Zarechnev on 20.03.2026.
//

import YCProductSDK
import CoreBluetooth
import Combine

typealias DeviceHandler = (any YuchengDeviceEvent) -> Void
typealias StateHandler = (any YuchengDeviceStateEvent) -> Void
typealias SleepHandler = (any YuchengSleepEvent) -> Void
typealias HealthHandler = (any YuchengHealthEvent) -> Void
typealias AllDataHandler = (any YuchengAllEvent) -> Void
typealias UpdateHandler = (any YuchengUpdateEvent) -> Void
typealias AssetPathHandler = (String) -> String;

public class YuchengCore {
    
    static let shared = YuchengCore()
    
    static let TIME_TO_TIMEOUT = 15.0;
    static let TIME_TO_TIMEOUT_RESET = 30.0;
    static let TIME_TO_SCAN = 15.0;
    static let TIME_TO_SCAN_TIMEOUT = 20.0;
    static let TIME_TO_RECONNECT = 20;
    static let TIME_TO_QUERY_MAC_ADDR = 10;
    var ringState: YuchengDeviceState = YuchengDeviceState.unknown
    private var onState: StateHandler? = nil
    private var onDevice: DeviceHandler? = nil
    var currentDevice: CBPeripheral? = nil
    private var scannedDevices: [CBPeripheral] = [];
    var index = 0
    
    var reconnectMacAddress: String = ""
    var scannedDevicesToUpdate: [CBPeripheral] = [];
    /// Limit on number of repeated scans
    static let REPEAT_SCAN_JL_FORCE_OTA_COUNT = 10
    static let REALTIME_TIMEOUT = 90;
    /// Number of repeated scans
    var repeatScanJLCount: Int = 0
    /// Connect back to device address
    var filePathToUpdate: String = ""
    var isUpgradeCompleted = false
    var isUiUpgradeCompleted = false
    
    private let initQueue = DispatchQueue(label: "YcInitQueue.lock")
    
    private var isInit = false
    
    private init() {}
    
    deinit {
        NotificationCenter.default.removeObserver(
            self,
            name: YCProduct.deviceStateNotification,
            object: nil
        )
    }
    
    @objc func deviceStateChange(_ ntf: Notification) {
        HistoryReadSafety.invalidateAll()
        guard let info = ntf.userInfo as? [String: Any],
              let state = info[YCProduct.connecteStateKey] as? YCProductState else {
            return
        }
        YuchengDiagnostics.shared.summary("ble_state", "sdk_state=\(state.rawValue)")
        if (state == YCProductState.connected) {
            self.ringState = YuchengDeviceState.connected
            self.onState?(YuchengDeviceStateDataEvent(state: YuchengDeviceState.connected))
        } else if (state == YCProductState.connectedFailed) {
            self.ringState = YuchengDeviceState.connectedFailed
            self.onState?(YuchengDeviceStateDataEvent(state: YuchengDeviceState.connectedFailed))
        } else if (state == YCProductState.disconnected) {
            self.ringState = YuchengDeviceState.disconnected
            self.onState?(YuchengDeviceStateDataEvent(state: YuchengDeviceState.disconnected))
        } else if (state == YCProductState.unavailable) {
            self.ringState = YuchengDeviceState.unavailable
            self.onState?(YuchengDeviceStateDataEvent(state: YuchengDeviceState.unavailable))
        } else if (state == YCProductState.timeout) {
            self.ringState = YuchengDeviceState.timeOut
            self.onState?(YuchengDeviceStateDataEvent(state: YuchengDeviceState.timeOut))
        } else if (state == YCProductState.succeed) {
            self.ringState = YuchengDeviceState.readWriteOK
            self.onState?(YuchengDeviceStateDataEvent(state: YuchengDeviceState.readWriteOK))
            currentDevice = YCProduct.shared.currentPeripheral
            if (currentDevice != nil && !(currentDevice?.macAddress.isEmpty ?? true)) {
                self.onDevice?(YuchengDeviceDataEvent(index: Int64(self.index), mac: currentDevice!.macAddress, isReconnected: true, deviceName: currentDevice!.name ?? ""))
            }
        } else {
            self.ringState = YuchengDeviceState.unknown
            self.onState?(YuchengDeviceStateDataEvent(state: YuchengDeviceState.unknown))
        }
    }
    
    func initialize(onState: StateHandler? = nil, onDevice: DeviceHandler? = nil) {
        initQueue.sync {
            if (isInit) {
                return
            }
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(self.deviceStateChange(_:)),
                name: YCProduct.deviceStateNotification,
                object: nil
            )
            self.onState = onState
            self.onDevice = onDevice
            isInit = true
        }
    }
    
    // Имя не идентифицирует кольцо: один MAC сравниваем независимо от регистра и разделителя.
    static func normalizedConnectionMAC(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let compact = trimmed.replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: "-", with: "").uppercased()
        guard compact.count == 12,
              compact.unicodeScalars.allSatisfy({ (48...57).contains($0.value) || (65...70).contains($0.value) }) else { return nil }
        return stride(from: 0, to: 12, by: 2).map { offset in
            let start = compact.index(compact.startIndex, offsetBy: offset)
            return String(compact[start..<compact.index(start, offsetBy: 2)])
        }.joined(separator: ":")
    }

    func scanDevices(scanTimeInSeconds: Double?, onDevice: DeviceHandler? = nil) -> AnyPublisher<[YuchengDevice], Error> {
        let completer = Completer<[YuchengDevice]>()
        let lastConnectedDevice = YCProduct.shared.currentPeripheral;
        var ycDevices: [YuchengDevice] = [];
        do {
            YCProduct.scanningDevice(delayTime: scanTimeInSeconds ?? YuchengCore.TIME_TO_SCAN) { devices, error in
                if (error != nil) {
                    onDevice?(YuchengDeviceCompleteEvent(completed: false))
                    completer.complete(ycDevices)
                } else {
                    self.scannedDevices = devices;
                    for device in devices {
                        DispatchQueue.main.async {
                            let deviceMac = device.macAddress
                            let deviceName = device.name
                            guard let normalizedMac = Self.normalizedConnectionMAC(deviceMac) else { return }
                            let isReconnected = lastConnectedDevice?.state == .connected && Self.normalizedConnectionMAC(lastConnectedDevice?.macAddress ?? "") == normalizedMac && self.isConnected()
                            if isReconnected { self.currentDevice = device }
                            if (!ycDevices.contains(where: { dev in
                                Self.normalizedConnectionMAC(dev.uuid) == normalizedMac
                            })) {
                                let ycDevice = YuchengDevice(index: Int64(self.index), deviceName: device.name ?? "", uuid: device.macAddress, isReconnected: isReconnected)
                                onDevice?(YuchengDeviceDataEvent(index: Int64(self.index), mac: deviceMac, isReconnected: ycDevice.isReconnected, deviceName: deviceName ?? device.deviceModel))
                                self.index += 1
                                ycDevices.append(ycDevice)
                            }
                        }
                    }
                }
            }
        } catch (let e) {
            onDevice?(YuchengDeviceCompleteEvent(completed: false))
            completer.completeError(e)
        }

        
        DispatchQueue.main.asyncAfter(deadline: .now() + YuchengCore.TIME_TO_SCAN_TIMEOUT) {
            if (completer.isCompleted) {
                return;
            }
            if (ycDevices.isEmpty) {
                onDevice?(YuchengDeviceTimeOutEvent(isTimeout: true))
            } else {
                onDevice?(YuchengDeviceCompleteEvent(completed: true))
            }
            completer.complete(ycDevices)
        }
        
        return completer.future
    }
    
    func connect(device: YuchengDevice, connectTimeInSeconds: Int64?, onDevice: DeviceHandler? = nil) -> AnyPublisher<Bool, Error> {
        let timeout = connectTimeInSeconds ?? Int64((YuchengCore.TIME_TO_TIMEOUT + 10))
        let completer = Completer<Bool>()
        guard let expectedMac = Self.normalizedConnectionMAC(device.uuid) else {
            completer.completeError(NoDeviceError.noDevice("A valid device MAC is required"))
            return completer.future
        }
        if let live = YCProduct.shared.currentPeripheral,
           live.state == .connected, isConnected(),
           Self.normalizedConnectionMAC(live.macAddress) == expectedMac {
            self.currentDevice = live
            completer.complete(true)
            return completer.future
        }

        if !self.scannedDevices.contains(where: { Self.normalizedConnectionMAC($0.macAddress) == expectedMac }) {
            let sub = scanDevices(scanTimeInSeconds: Double(timeout) - 5)
            YuchengCancelableStore.shared.subscribe(sub) { result in
                switch (result) {
                case .finished:
                    if (self.scannedDevices.isEmpty) {
                        completer.completeError(NoDeviceError.noDevice("No device found"))
                    }
                    break;
                case .failure(let e):
                    completer.completeError(e)
                    break;
                }
            } receiveValue: { devices in
                if (devices.isEmpty) {
                    completer.completeError(NoDeviceError.noDevice("No device found"))
                    return
                }
                    let foundDevice = devices.first { ycDevice in
                        Self.normalizedConnectionMAC(ycDevice.uuid) == expectedMac
                    }
                    if (foundDevice == nil) {
                        completer.completeError(NoDeviceError.noDevice("No device found"))
                        return
                    }
                    let conSub = self.internalConnect(device: foundDevice!, timeout: Int(timeout), onDevice: onDevice)
                    YuchengCancelableStore.shared.subscribe(conSub) { conRes in
                        switch (conRes) {
                        case .failure(let e):
                            completer.completeError(e)
                        case .finished:
                            break;
                        }
                    } receiveValue: { conRes in
                        completer.complete(conRes)
                    }
            }


            return completer.future
        }
        
    
        let sub = self.internalConnect(device: device, timeout: Int(timeout) - 5, onDevice: onDevice)
        YuchengCancelableStore.shared.subscribe(sub) { result in
            switch (result) {
            case .failure(let e):
                completer.completeError(e)
            case .finished:
                break;
            }
        } receiveValue: { result in
            completer.complete(result)
        }


        return completer.future
    }
    
    private func internalConnect(device: YuchengDevice, timeout: Int, onDevice: DeviceHandler? = nil) -> AnyPublisher<Bool, Error> {
        let completer = Completer<Bool>()
        guard let expectedMac = Self.normalizedConnectionMAC(device.uuid) else {
            completer.completeError(NoDeviceError.noDevice("A valid device MAC is required"))
            return completer.future
        }
        let scanned = scannedDevices.first { Self.normalizedConnectionMAC($0.macAddress) == expectedMac }
        let live = YCProduct.shared.currentPeripheral
        let matchingLive = live.flatMap { Self.normalizedConnectionMAC($0.macAddress) == expectedMac ? $0 : nil }
        guard let target = scanned ?? matchingLive else {
            completer.completeError(NoDeviceError.noDevice("Requested device not found"))
            return completer.future
        }
        self.currentDevice = target

        HistoryReadSafety.invalidateAll()
        YCProduct.connectDevice(target) { state, error in
            guard !completer.isCompleted else { return }
            if let error = error {
                completer.completeError(error)
            } else {
                if state == .connected {
                    guard let actual = YCProduct.shared.currentPeripheral,
                          actual.state == .connected,
                          Self.normalizedConnectionMAC(actual.macAddress) == expectedMac else {
                        completer.completeError(NoDeviceError.noDevice("Connected device does not match requested MAC"))
                        return
                    }
                    let device = Optional(actual)
                    let mac = actual.macAddress;
                    let name = device?.name ?? "";
                    completer.complete(true)
                    if (device != nil) {
                        YuchengCore.shared.currentDevice = device
                        let isOtaForce = YCProduct.isJLDeviceForceOTA()
                        if (isOtaForce) {
                            self.reconnectMacAddress = mac
                            self.connectForceOtaDevice(onUpdate: nil) { res in }
                        }
                        DispatchQueue.main.async(execute:  {
                            onDevice?(YuchengDeviceDataEvent(index: Int64(self.index), mac: mac, isReconnected: false, deviceName: name))
                        })
                    }
                } else {
                    completer.complete(false)
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(Int(timeout))) {
            if (completer.isCompleted) {
                return;
            }
            self.onState?(YuchengDeviceStateTimeOutEvent(isTimeout: true))
            completer.complete(false)
        }
        return completer.future
    }
    
    func reconnect(uuid: String?, reconnectTimeInSeconds: Int64?, onDevice: DeviceHandler? = nil) -> AnyPublisher<Bool, Error> {
        let completer = Completer<Bool>()
        guard let expectedMac = Self.normalizedConnectionMAC(uuid ?? "") else {
            completer.completeError(NoDeviceError.noDevice("A valid device MAC is required"))
            return completer.future
        }
        func matches(_ device: CBPeripheral?) -> Bool {
            device.map { Self.normalizedConnectionMAC($0.macAddress) == expectedMac } ?? false
        }
        func completeConnected() {
            guard !completer.isCompleted else { return }
            guard let device = YCProduct.shared.currentPeripheral,
                  device.state == .connected, matches(device) else {
                completer.complete(false)
                return
            }
            self.currentDevice = device
            let event = YuchengDeviceDataEvent(index: Int64(self.index), mac: device.macAddress,
                isReconnected: true, deviceName: device.name ?? "")
            self.index += 1
            DispatchQueue.main.async {
                self.onState?(YuchengDeviceStateDataEvent(state: .readWriteOK))
                onDevice?(event)
            }
            completer.complete(true)
        }
        if let live = YCProduct.shared.currentPeripheral,
           live.state == .connected, matches(live), isConnected() {
            completeConnected()
            return completer.future
        }
        let rememberedTarget = self.currentDevice
        // OTA сохраняем, но восстановление чужого кольца по текущему SDK-состоянию запрещено.
        if YCProduct.isJLDeviceForceOTA(), matches(YCProduct.shared.currentPeripheral) {
            self.currentDevice = YCProduct.shared.currentPeripheral
            self.reconnectMacAddress = expectedMac
            self.connectForceOtaDevice(onUpdate: nil) { _ in }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(YuchengCore.TIME_TO_QUERY_MAC_ADDR)) {
            guard !completer.isCompleted else { return }
            YCProduct.queryDeviceMacAddress { state, response in
                guard !completer.isCompleted else { return }
                let live = YCProduct.shared.currentPeripheral
                if state == .succeed,
                   let mac = response as? String,
                   Self.normalizedConnectionMAC(mac) == expectedMac,
                   live?.state == .connected, matches(live) {
                    completeConnected()
                    return
                }
                // SDK мог вернуть старое устройство или nil. Не подменяем запрошенный MAC.
                let candidate = matches(live) ? live : rememberedTarget
                guard let target = candidate, matches(target) else {
                    completer.complete(false)
                    return
                }
                HistoryReadSafety.invalidateAll()
                YCProduct.connectDevice(target) { state, error in
                    guard !completer.isCompleted else { return }
                    if let error {
                        completer.completeError(error)
                    } else if state == .connected {
                        if YCProduct.isJLDeviceForceOTA(), matches(YCProduct.shared.currentPeripheral) {
                            self.reconnectMacAddress = expectedMac
                            self.connectForceOtaDevice(onUpdate: nil) { _ in }
                        }
                        completeConnected()
                    } else {
                        completer.complete(false)
                    }
                }
            }
        }
        let timeout = max(1, reconnectTimeInSeconds ?? Int64(YuchengCore.TIME_TO_RECONNECT))
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(Int(timeout))) {
            if !completer.isCompleted { completer.complete(false) }
        }
        return completer.future
    }

    func disconnect() -> AnyPublisher<Void, Error> {
        let completer = Completer<Void>()
        HistoryReadSafety.invalidateAll()
        YCProduct.disconnectDevice(YuchengCore.shared.currentDevice ?? YCProduct.shared.currentPeripheral) { state, error in
            if let error = error {
                completer.completeError(error)
            } else {
                completer.complete(())
            }
            YuchengCore.shared.currentDevice = nil
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            if (completer.isCompleted) {
                return;
            }
            completer.complete(())
        }
        return completer.future
    }
    
    func getDefaultStartAndEndDate() -> (start: Int64, end: Int64) {
        var startComponents = DateComponents()
        startComponents.weekOfYear = -1
        startComponents.day = -1
        var endComponents = DateComponents()
        endComponents.day = 1
        let date = Date().localDate()
        let currentDate = Calendar.current.startOfDay(for: date).localDate()
        let startDate = Calendar.current.date(byAdding: startComponents, to: currentDate)
        let endDate = Calendar.current.date(byAdding: endComponents, to: currentDate)
        let start = Int64(startDate?.timeIntervalSince1970 ?? 0).toMilliseconds()
        let end = Int64(endDate?.timeIntervalSince1970 ?? 0).toMilliseconds()
        return (start: start, end: end)
    }
    
    func getSleepHistory(startTimestamp: Int64?, endTimestamp: Int64?, issueReceipt: Bool, sleepConverter: YuchengSleepDataConverter, onSleepData: SleepHandler? = nil) -> AnyPublisher<YuchengSleepHistory, Error> {
        let completer = Completer<YuchengSleepHistory>()
        let safety = HistoryReadSafety.sleep
        guard let read = safety.beginRead() else {
            completer.completeError(NSError(domain: "YuchengHistory", code: 3, userInfo: [NSLocalizedDescriptionKey: "History clear is in progress"]))
            return completer.future
        }
        var finished = false
        func finish(_ result: Result<[YuchengSleepData], Error>, complete: Bool) {
            guard !finished else { return }
            finished = true
            switch result {
            case .success(let data):
                let types: [YCDeleteHealthDataType] = issueReceipt && complete && !data.isEmpty ? [.sleep] : []
                let token = safety.finishRead(read, types: types)
                completer.complete(YuchengSleepHistory(data: data, cleanupReceipt: token))
                data.forEach { onSleepData?(YuchengSleepDataEvent(sleepData: $0)) }
            case .failure(let error):
                safety.finishRead(read)
                completer.completeError(error)
            }
        }
        guard isConnected(), let device = read.peripheral, device.state == .connected else {
            finish(.failure(NoConnectionException()), complete: false)
            return completer.future
        }
        let defaults = getDefaultStartAndEndDate()
        let start = startTimestamp ?? defaults.start
        let end = endTimestamp ?? defaults.end
        guard start < end else {
            let message = "Start timestamp must precede end timestamp"
            onSleepData?(YuchengSleepErrorEvent(error: message))
            finish(.failure(NSError(domain: "YuchengHistory", code: 1, userInfo: [NSLocalizedDescriptionKey: message])), complete: false)
            return completer.future
        }
        let sleepDiagnosticSession = YuchengDiagnostics.shared.detailedSession()
        YuchengDiagnostics.shared.summary("history_requested", "category=sleep")
        YCProduct.queryHealthData(device, dataType: .sleep) { state, response in
            DispatchQueue.main.async {
                let rows = response as? [YCHealthDataSleep]
                guard !finished else {
                    YuchengDiagnostics.shared.summary("history_late_callback", "category=sleep")
                    return
                }
                YuchengHistoryDiagnostics.callback("sleep", state: state, count: rows?.count)
                if state == .noRecord {
                    finish(.success([]), complete: true)
                } else if state == .succeed, let rows {
                    YuchengHistoryDiagnostics.sleep(rows, session: sleepDiagnosticSession)
                    let all = rows.map { sleepConverter.convert(sleepDataFromDevice: $0) }
                    let data = all.filter { $0.startTimeStamp >= start && $0.endTimeStamp <= end }
                    YuchengDiagnostics.shared.summary("history_filtered", "category=sleep returned=\(data.count)")
                    finish(.success(data), complete: data.count == all.count)
                } else {
                    let error = NSError(domain: "YuchengHistory", code: 2, userInfo: [NSLocalizedDescriptionKey: "Sleep history query failed: \(state)"])
                    onSleepData?(YuchengSleepErrorEvent(error: error.localizedDescription))
                    finish(.failure(error), complete: false)
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + YuchengCore.TIME_TO_TIMEOUT) {
            guard !finished else { return }
            YuchengDiagnostics.shared.summary("history_timeout", "category=sleep")
            onSleepData?(YuchengSleepTimeOutEvent(isTimeout: true))
            finish(.failure(TimeoutError()), complete: false)
        }
        return completer.future.handleEvents(receiveCancel: {
            DispatchQueue.main.async {
                finish(.failure(CancellationError()), complete: false)
            }
        }).eraseToAnyPublisher()
    }

    func getHealthSportHistory(startTimestamp: Int64?, endTimestamp: Int64?, issueReceipt: Bool, sportConverter: YuchengSportDataConverter, healthConverter: YuchengHealthDataConverter, onHealth: HealthHandler? = nil) -> AnyPublisher<YuchengHealthSportHistory, Error> {
        let completer = Completer<YuchengHealthSportHistory>()
        let safety = HistoryReadSafety.health
        guard let read = safety.beginRead() else {
            completer.completeError(NSError(domain: "YuchengHistory", code: 3, userInfo: [NSLocalizedDescriptionKey: "History clear is in progress"]))
            return completer.future
        }
        var finished = false
        var healthDone = false
        var sportDone = false
        var health: [YuchengHealthData] = []
        var sport: [YuchengSportData] = []
        var errors: [Error] = []
        var filtered = false
        func finish(cancelled: Bool = false) {
            guard !finished else { return }
            finished = true
            let complete = healthDone && sportDone && errors.isEmpty && !cancelled
            var types: [YCDeleteHealthDataType] = []
            if issueReceipt && complete && !filtered {
                if !sport.isEmpty { types.append(.step) }
                if !health.isEmpty { types.append(.combinedData) }
            }
            let token = safety.finishRead(read, types: types)
            if cancelled {
                completer.completeError(CancellationError())
            } else if complete || !health.isEmpty || !sport.isEmpty {
                let data = YuchengHealthSportData(healthData: health, sportData: sport)
                completer.complete(YuchengHealthSportHistory(data: data, cleanupReceipt: token))
                onHealth?(YuchengHealthDataEvent(healthData: data))
            } else {
                completer.completeError(errors.first ?? TimeoutError())
            }
        }
        guard isConnected(), let device = read.peripheral, device.state == .connected else {
            errors.append(NoConnectionException())
            finish()
            return completer.future
        }
        let defaults = getDefaultStartAndEndDate()
        let start = startTimestamp ?? defaults.start
        let end = endTimestamp ?? defaults.end
        guard start < end else {
            let message = "Start timestamp must precede end timestamp"
            onHealth?(YuchengHealthErrorEvent(error: message))
            errors.append(NSError(domain: "YuchengHistory", code: 1, userInfo: [NSLocalizedDescriptionKey: message]))
            finish()
            return completer.future
        }
        let sportDiagnosticSession = YuchengDiagnostics.shared.detailedSession()
        YuchengDiagnostics.shared.summary("history_requested", "category=sport")
        YCProduct.queryHealthData(device, dataType: .step) { state, response in
            DispatchQueue.main.async {
                let rows = response as? [YCHealthDataStep]
                guard !finished && !sportDone else {
                    YuchengDiagnostics.shared.summary("history_late_callback", "category=sport")
                    return
                }
                YuchengHistoryDiagnostics.callback("sport", state: state, count: rows?.count)
                sportDone = true
                if state == .noRecord {
                    sport = []
                } else if state == .succeed, let rows {
                    YuchengHistoryDiagnostics.sport(rows, session: sportDiagnosticSession)
                    let all = rows.map { sportConverter.convert(sportDataFromDevice: $0) }
                    sport = all.filter { $0.startTimeStamp >= start && $0.endTimeStamp <= end }
                    YuchengDiagnostics.shared.summary("history_filtered", "category=sport returned=\(sport.count)")
                    filtered = filtered || sport.count != all.count
                } else {
                    errors.append(NSError(domain: "YuchengHistory", code: 2, userInfo: [NSLocalizedDescriptionKey: "Sport history query failed: \(state)"]))
                }
                if healthDone { finish() }
            }
        }
        let healthDiagnosticSession = YuchengDiagnostics.shared.detailedSession()
        YuchengDiagnostics.shared.summary("history_requested", "category=health")
        YCProduct.queryHealthData(device, dataType: .combinedData) { state, response in
            DispatchQueue.main.async {
                let rows = response as? [YCHealthDataCombinedData]
                guard !finished && !healthDone else {
                    YuchengDiagnostics.shared.summary("history_late_callback", "category=health")
                    return
                }
                YuchengHistoryDiagnostics.callback("health", state: state, count: rows?.count)
                healthDone = true
                if state == .noRecord {
                    health = []
                } else if state == .succeed, let rows {
                    YuchengHistoryDiagnostics.health(rows, session: healthDiagnosticSession)
                    let all = rows.map { healthConverter.convert(healthDataFromDevice: $0) }
                    health = all.filter { $0.startTimestamp >= start && $0.startTimestamp <= end }
                    YuchengDiagnostics.shared.summary("history_filtered", "category=health returned=\(health.count)")
                    filtered = filtered || health.count != all.count
                } else {
                    errors.append(NSError(domain: "YuchengHistory", code: 2, userInfo: [NSLocalizedDescriptionKey: "Health history query failed: \(state)"]))
                }
                if sportDone { finish() }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + YuchengCore.TIME_TO_TIMEOUT) {
            guard !finished else { return }
            YuchengDiagnostics.shared.summary("history_timeout", "category=health_sport health_done=\(healthDone) sport_done=\(sportDone)")
            onHealth?(YuchengHealthTimeOutEvent(isTimeout: true))
            finish()
        }
        return completer.future.handleEvents(receiveCancel: {
            DispatchQueue.main.async { finish(cancelled: true) }
        }).eraseToAnyPublisher()
    }

    func otaUpdate(device: CBPeripheral, path: String, onUpdate: UpdateHandler?, completion: @escaping (Result<Bool, any Error>) -> Void) {
        YCProduct.jlDeviceUpgradeFirmware(device, filePath: path) { state, progress, didSend in
            print("UPGRADE PROGRESS = " + String(progress))
            print("UPGRADE DID SEND = " + didSend.description)
            DispatchQueue.main.async {
                onUpdate?(YuchengUpdateProgressEvent(progress: Double(progress)))
            }
            switch (state) {
            case .start:
                print("UPGRADE START")
                DispatchQueue.main.async {
                    let timeStamp = Int64(Date().timeIntervalSince1970).toMilliseconds()
                    onUpdate?(YuchengUpdateStartEvent(startTimestamp: timeStamp))
                }
                break
            case .resourceUpdating:
                print("UPGRADE RESOURCE UPDATING")
                break
            case .updateResourceFinished:
                print("UPGRADE RESOURCE FINISHED")
                break
            case .uiUpdating:
                print("UPGRADE UI UPDATING")
                break
            case .updateUIFinished:
                if (self.isUiUpgradeCompleted) {
                    break
                }
                self.isUiUpgradeCompleted = true
                print("UPGRADE UI FINISHED")
                self.reconnectWithMacAddr(onUpdate: onUpdate, completion: completion)
                break
            case .upgrading:
                print("UPGRADE UPGRADING")
                break
            case .success:
                print("UPGRADE SUCCESS")
                if (!self.isUpgradeCompleted) {
                    completion(Result.success(true))
                    self.isUpgradeCompleted = true
                    DispatchQueue.main.async {
                        let timeStamp = Int64(Date().timeIntervalSince1970).toMilliseconds()
                        onUpdate?(YuchengUpdateCompleteEvent(completeTimestamp: timeStamp))
                    }
                }
                break
            case .failed:
                print("UPGRADE FAILED")
                if (!self.isUpgradeCompleted) {
                    completion(.failure(UpgradeFirmwareError.failed("Failed to upgrade!")))
                    DispatchQueue.main.async {
                        onUpdate?(YuchengUpdateErrorEvent(error: "Failed to upgrade!"))
                    }
                    self.isUpgradeCompleted = true
                }
                break
            @unknown default:
                print ("UPGRADE UNKNOWN")
                if (!self.isUpgradeCompleted) {
                    completion(.failure(UpgradeFirmwareError.failed("Unknown state")))
                    DispatchQueue.main.async {
                        onUpdate?(YuchengUpdateErrorEvent(error: "Failed to upgrade!"))
                    }
                    self.isUpgradeCompleted = true
                }
                break
            }
        }
    }
    /// Connecting devices back
    func reconnectWithMacAddr(onUpdate: UpdateHandler?, completion: @escaping (Result<Bool, any Error>) -> Void) {
        usleep(3_500_000)
        repeatScanJLCount = 0
        scanJLForceOtaDevice(onUpdate: onUpdate, completion: completion)
    }
    /// scan devices
    private func scanJLForceOtaDevice(onUpdate: UpdateHandler?, completion: @escaping (Result<Bool, any Error>) -> Void) {
        repeatScanJLCount += 1
        if repeatScanJLCount >= YuchengCore.REPEAT_SCAN_JL_FORCE_OTA_COUNT {
            return
        }
        // Search Device
        YCProduct.scanningDevice(delayTime: 6.0) { devices, error in
            if (devices.isEmpty) {
                YuchengCore.shared.currentDevice = YCProduct.shared.currentPeripheral
                if YuchengCore.shared.currentDevice != nil {
                    self.connectForceOtaDevice(onUpdate: onUpdate, completion: completion)
                }
            }
            for device in devices {
                if (!self.scannedDevicesToUpdate.contains(device)) {
                    self.scannedDevicesToUpdate.append(device)
                    self.connectForceOtaDevice(onUpdate: onUpdate, completion: completion)
                }
            }
        }
    }
    /// Reconnect equipment
    private func connectForceOtaDevice(onUpdate: UpdateHandler?, completion: @escaping (Result<Bool, any Error>) -> Void) {
        if (self.scannedDevicesToUpdate.isEmpty && YuchengCore.shared.currentDevice != nil) {
            let device = YuchengCore.shared.currentDevice!
            if device.macAddress.uppercased() == YuchengCore.shared.reconnectMacAddress.uppercased() {
                HistoryReadSafety.invalidateAll()
                YCProduct.connectDevice(device) { [weak self] state, _ in
                    if state == .connected {
                        self?.otaUpdate(device: device, path: self?.filePathToUpdate ?? "", onUpdate: onUpdate, completion: completion)
                    } else {
                        self?.scanJLForceOtaDevice(onUpdate: onUpdate, completion: completion)
                    }
                }
                return
            }
        } else {
            for device in scannedDevicesToUpdate {
                if device.macAddress.uppercased() == YuchengCore.shared.reconnectMacAddress.uppercased() {
                    HistoryReadSafety.invalidateAll()
                    YCProduct.connectDevice(device) { [weak self] state, _ in
                        if state == .connected {
                            self?.otaUpdate(device: device, path: self?.filePathToUpdate ?? "", onUpdate: onUpdate, completion: completion)
                        } else {
                            self?.scanJLForceOtaDevice(onUpdate: onUpdate, completion: completion)
                        }
                    }
                    return
                }
            }
        }
        scanJLForceOtaDevice(onUpdate: onUpdate, completion: completion)
    }
    
    func isConnected() -> Bool {
        let isConn = ringState == .connected || ringState == .readWriteOK
        return isConn
    }
}

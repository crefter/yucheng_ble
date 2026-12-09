import Foundation
import Combine

var scenario = CommandLine.arguments[1]
var recordedCategories: [String] = []
struct NoConnectionException: Error {}
enum YuchengDeviceState { case connected, connectedFailed, disconnected, unavailable, timeOut, readWriteOK, unknown }
struct YuchengDeviceStateDataEvent { let state: YuchengDeviceState }
struct YuchengDeviceDataEvent { let index: Int64; let mac: String; let isReconnected: Bool; let deviceName: String }
class Device { var macAddress = ""; var name: String?; var state = YCProductState.connected }
typealias CBPeripheral = Device
enum YCProductState: Int { case succeed, failed, noRecord, timeout, connected, connectedFailed, disconnected, unavailable }
enum YCDeleteHealthDataType { case sleep, step, combinedData }
enum YCQueryHealthDataType: Hashable { case sleep, step, combinedData }
struct YCHealthDataSleep { var start: Int64 = 10 }
struct YCHealthDataStep {}
struct YCHealthDataCombinedData { var start: Int64 = 10 }
final class YuchengDiagnostics {
    static let shared = YuchengDiagnostics()
    func summary(_ event: String, _ fields: String) {}
    func detailedSession() -> Int? { nil }
}
enum YuchengHistoryDiagnostics {
    static func callback(_ category: String, state: YCProductState, count: Int?) {}
    static func sleep(_ rows: [YCHealthDataSleep], session: Int?) { recordedCategories.append("sleep") }
    static func sport(_ rows: [YCHealthDataStep], session: Int?) { recordedCategories.append("sport") }
    static func health(_ rows: [YCHealthDataCombinedData], session: Int?) { recordedCategories.append("health") }
}

struct YuchengSleepData { var startTimeStamp: Int64 = 10; var endTimeStamp: Int64 = 20 }
struct YuchengSportData { var startTimeStamp: Int64 = 10; var endTimeStamp: Int64 = 20 }
struct YuchengHealthData { var startTimestamp: Int64 = 10 }
struct YuchengHealthSportData { var healthData: [YuchengHealthData]; var sportData: [YuchengSportData] }
struct YuchengSleepHistory { var data: [YuchengSleepData]; var cleanupReceipt: String? }
struct YuchengHealthSportHistory { var data: YuchengHealthSportData; var cleanupReceipt: String? }
class YuchengSleepDataConverter { func convert(sleepDataFromDevice: YCHealthDataSleep) -> YuchengSleepData { YuchengSleepData(startTimeStamp: sleepDataFromDevice.start) } }
class YuchengSportDataConverter { func convert(sportDataFromDevice: YCHealthDataStep) -> YuchengSportData { YuchengSportData() } }
class YuchengHealthDataConverter { func convert(healthDataFromDevice: YCHealthDataCombinedData) -> YuchengHealthData { YuchengHealthData(startTimestamp: healthDataFromDevice.start) } }
protocol SleepEvent {}
protocol HealthEvent {}
struct YuchengSleepErrorEvent: SleepEvent { let error: String }
struct YuchengSleepDataEvent: SleepEvent { let sleepData: YuchengSleepData }
struct YuchengSleepTimeOutEvent: SleepEvent { let isTimeout: Bool }
struct YuchengHealthErrorEvent: HealthEvent { let error: String }
struct YuchengHealthDataEvent: HealthEvent { let healthData: YuchengHealthSportData }
struct YuchengHealthTimeOutEvent: HealthEvent { let isTimeout: Bool }
struct YuchengAllData { var sleepData: [YuchengSleepData]; var healthSportData: YuchengHealthSportData }
protocol AllEvent {}
struct YuchengAllDataEvent: AllEvent { var data: YuchengAllData }
struct YuchengAllTimeOutEvent: AllEvent { var isTimeout: Bool }
final class HistoryHost {
    let sleepConverter = YuchengSleepDataConverter()
    let healthConverter = YuchengHealthDataConverter()
    let sportConverter = YuchengSportDataConverter()
    var onSleepData: (SleepEvent) -> Void = { _ in }
    var onHealth: HealthHandler = { _ in }
    var onAllData: (AllEvent) -> Void = { _ in }
    func getDefaultStartAndEndDate() -> (start: Int64, end: Int64) { (0, 100) }
}
typealias SleepHandler = (SleepEvent) -> Void
typealias HealthHandler = (HealthEvent) -> Void

class YCProduct {
    static let connecteStateKey = "state"
    static var deleteCalls: Int { deletedTypes.count }
    static var deletedTypes: [YCDeleteHealthDataType] = []
    static var queriedPeers: [Device?] = []
    static var deletedPeers: [Device?] = []
    static var queryCalls = 0
    static func deleteHealthData(_ device: Device?, dataType: YCDeleteHealthDataType,
                                 completion: @escaping (YCProductState, Any?) -> Void) {
        deletedTypes.append(dataType)
        deletedPeers.append(device)
        if scenario == "token_delete_timeout" { return }
        let state: YCProductState = scenario == "token_delete_failure" ? .failed : .succeed
        DispatchQueue.main.async { completion(state, nil); completion(state, nil) }
    }
    static let shared = YCProduct()
    var currentPeripheral: Device? = Device()
    static func queryHealthData(_ device: Device?, dataType: YCQueryHealthDataType,
                                completion: @escaping (YCProductState, Any?) -> Void) {
        queryCalls += 1
        queriedPeers.append(device)
        let data: Any = dataType == .sleep ? [YCHealthDataSleep()] as Any :
            dataType == .step ? [YCHealthDataStep()] as Any : [YCHealthDataCombinedData()] as Any
        let empty: Any = dataType == .sleep ? [YCHealthDataSleep]() as Any :
            dataType == .step ? [YCHealthDataStep]() as Any : [YCHealthDataCombinedData]() as Any
        var state = YCProductState.succeed
        var response: Any? = data
        var delay = 0.005
        if scenario.hasSuffix("_timeout") && !scenario.contains("partial") && scenario != "token_delete_timeout" { return }
        if scenario.hasSuffix("_error") && !scenario.contains("partial") && scenario != "health_empty_error" { state = .failed; response = nil }
        if scenario.hasSuffix("_empty") { response = empty }
        if scenario == "token_health_only" && dataType == .step || scenario == "token_sport_only" && dataType == .combinedData {
            state = .noRecord
            response = nil
        }
        if scenario == "token_filtered_sleep" { response = [YCHealthDataSleep(), YCHealthDataSleep(start: 15)] }
        if scenario == "token_filtered_health" && dataType == .combinedData {
            response = [YCHealthDataCombinedData(), YCHealthDataCombinedData(start: 15)]
        }

        if scenario.hasSuffix("_no_record") { state = .noRecord; response = nil }
        if scenario == "health_empty_error" { state = dataType == .step ? .failed : .succeed; response = dataType == .step ? nil : empty }
        if scenario.hasPrefix("health_partial") && dataType == .step || scenario.hasPrefix("sport_partial") && dataType == .combinedData {
            if scenario.hasSuffix("timeout") { return }
            state = .failed; response = nil
        }
        if scenario.hasSuffix("_late") { delay = 0.07 }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { completion(state, response) }
        if scenario.hasSuffix("_duplicate") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.012) { completion(state, response) }
        }
    }
}

func pump(_ duration: Double = 0.03) { RunLoop.main.run(until: Date().addingTimeInterval(duration)) }
func changeState(_ state: YCProductState) {
    YuchengCore.shared.deviceStateChange(Notification(name: Notification.Name("deviceState"),
        userInfo: [YCProduct.connecteStateKey: state]))
}
let host = HistoryHost()
func readSleep(start: Int64 = 0) -> String? {
    var token: String?
    host.getSleepHistory(startTimestamp: start, endTimestamp: 100) { token = (try? $0.get())?.cleanupReceipt }
    pump()
    return token
}
func readHealth(start: Int64 = 0) -> String? {
    var token: String?
    host.getHealthSportHistory(startTimestamp: start, endTimestamp: 100) { token = (try? $0.get())?.cleanupReceipt }
    pump()
    return token
}
func deleteSleep(_ token: String?) -> Bool {
    var result: Bool?
    host.deleteSleepData(cleanupReceipt: token) { result = try? $0.get() }
    pump()
    return result == true
}
func deleteHealth(_ token: String?) -> Bool {
    var result: Bool?
    host.deleteHealthSportData(cleanupReceipt: token) { result = try? $0.get() }
    pump()
    return result == true
}
if scenario.hasPrefix("token_") {
    switch scenario {
    case "token_replay":
        let token = readSleep()!
        precondition(!deleteSleep(nil) && !deleteSleep("wrong") && deleteSleep(token) && !deleteSleep(token))
        precondition(YCProduct.deleteCalls == 1)
    case "token_wrong_category":
        let sleep = readSleep()!
        let health = readHealth()!
        precondition(!deleteHealth(sleep) && !deleteSleep(health) && YCProduct.deleteCalls == 0)
        precondition(deleteHealth(health) && deleteSleep(sleep) && YCProduct.deleteCalls == 3)
    case "token_other_ring", "token_offline", "token_same_ring_reconnect":
        let token = readSleep()!
        if scenario == "token_other_ring" { YCProduct.shared.currentPeripheral = Device() }
        if scenario == "token_offline" { YCProduct.shared.currentPeripheral?.state = .disconnected }
        if scenario == "token_same_ring_reconnect" { changeState(.disconnected); changeState(.succeed) }
        precondition(!deleteSleep(token) && YCProduct.deleteCalls == 0)
    case "token_connection_during_read":
        var result: YuchengSleepHistory?
        host.getSleepHistory(startTimestamp: 0, endTimestamp: 100) { result = try? $0.get() }
        changeState(.disconnected)
        changeState(.succeed)
        pump()
        precondition(result?.data.count == 1 && result?.cleanupReceipt == nil)
    case "token_overlapping_reads":
        var reads: [YuchengSleepHistory] = []
        for _ in 0..<2 {
            host.getSleepHistory(startTimestamp: 0, endTimestamp: 100) { reads.append(try! $0.get()) }
        }
        pump()
        precondition(reads.count == 2 && reads.allSatisfy { $0.cleanupReceipt == nil })
        precondition(deleteSleep(readSleep()))
    case "token_replaced_read":
        let first = readHealth()!
        let second = readHealth()!
        precondition(first != second && !deleteHealth(first) && deleteHealth(second))
    case "token_legacy_sleep", "token_legacy_health", "token_get_all":
        let sleep = readSleep()!
        let health = readHealth()!
        var replies = 0
        if scenario == "token_get_all" {
            host.getAllData(startTimestamp: 0, endTimestamp: 100) { _ in replies += 1 }
        } else if scenario == "token_legacy_sleep" {
            host.getSleepData(startTimestamp: 0, endTimestamp: 100) { _ in replies += 1 }
        } else {
            host.getHealthSportData(startTimestamp: 0, endTimestamp: 100) { _ in replies += 1 }
        }
        pump()
        precondition(replies == 1)
        precondition(deleteSleep(sleep) == (scenario == "token_legacy_health"))
        precondition(deleteHealth(health) == (scenario == "token_legacy_sleep"))
    case "token_while_deleting", "token_reconnect_mid_delete":
        let token = readHealth()!
        var result: Bool?
        host.deleteHealthSportData(cleanupReceipt: token) { result = try? $0.get() }
        if scenario == "token_reconnect_mid_delete" {
            changeState(.disconnected)
            changeState(.succeed)
        } else {
            host.getHealthSportHistory(startTimestamp: 0, endTimestamp: 100) { precondition((try? $0.get()) == nil) }
        }
        pump()
        precondition(result == false && YCProduct.deletedTypes == [.step] && !deleteHealth(token))
    case "token_delete_failure", "token_delete_timeout":
        let token = readHealth()!
        var replies: [Bool] = []
        host.deleteHealthSportData(cleanupReceipt: token) { replies.append(try! $0.get()) }
        pump(0.09)
        precondition(replies == [false] && YCProduct.deletedTypes == [.step] && !deleteHealth(token))
    case "token_filtered_sleep":
        var result: YuchengSleepHistory?
        host.getSleepHistory(startTimestamp: 12, endTimestamp: 100) { result = try? $0.get() }
        pump()
        precondition(result?.data.count == 1 && result?.cleanupReceipt == nil && !deleteSleep(nil))
    case "token_filtered_health":
        var result: YuchengHealthSportHistory?
        host.getHealthSportHistory(startTimestamp: 12, endTimestamp: 100) { result = try? $0.get() }
        pump()
        precondition(result?.data.healthData.count == 1 && result?.cleanupReceipt == nil && !deleteHealth(nil))
    case "token_health_only", "token_sport_only":
        precondition(deleteHealth(readHealth()))
        precondition(YCProduct.deletedTypes == (scenario == "token_health_only" ? [.combinedData] : [.step]))
    case "token_read_after_partial":
        scenario = "health_partial_error"
        precondition(readHealth() == nil)
        scenario = "health_success"
        precondition(deleteHealth(readHealth()) && YCProduct.deleteCalls == 2)
    case "token_stale_cache":
        let live = YCProduct.shared.currentPeripheral!
        YuchengCore.shared.currentDevice = Device()
        precondition(deleteSleep(readSleep()))
        precondition(YCProduct.queriedPeers.allSatisfy { $0 === live } && YCProduct.deletedPeers.allSatisfy { $0 === live })
    default: preconditionFailure()
    }
    exit(0)
}

var token: String?
var values = 0
var failures = 0
var completions = 0
var dataEvents = 0
var timeoutEvents = 0
var receivedSleep = -1
var receivedHealth = -1
var receivedSport = -1
var subscription: AnyCancellable?
let invalid = scenario.hasSuffix("_invalid")
if scenario.hasPrefix("all_") {
    let host = HistoryHost()
    host.onSleepData = { if $0 is YuchengSleepDataEvent { dataEvents += 1 } }
    host.onAllData = { if $0 is YuchengAllTimeOutEvent { timeoutEvents += 1 } }
    host.getAllData(startTimestamp: invalid ? 100 : 0, endTimestamp: 100) {
        completions += 1
        if let value = try? $0.get() { receivedSleep = value.sleepData.count }
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.12))
    precondition(completions == 1)
    switch scenario {
    case "all_invalid":
        precondition(YCProduct.queryCalls == 0 && receivedSleep == 0 && recordedCategories.isEmpty)
    case "all_late":
        precondition(timeoutEvents == 1 && dataEvents == 0 && receivedSleep == 0 && recordedCategories.isEmpty)
    case "all_duplicate":
        precondition(timeoutEvents == 0 && dataEvents == 1 && receivedSleep == 1)
        precondition(recordedCategories.sorted() == ["health", "sleep", "sport"])
    default:
        preconditionFailure()
    }
    exit(0)
}
if scenario.hasPrefix("sleep") {
    subscription = YuchengCore.shared.getSleepHistory(startTimestamp: invalid ? 100 : 0, endTimestamp: 100, issueReceipt: true,
        sleepConverter: YuchengSleepDataConverter(), onSleepData: { event in
            if event is YuchengSleepDataEvent { dataEvents += 1 }
            if event is YuchengSleepTimeOutEvent { timeoutEvents += 1 }
        }).sink(receiveCompletion: { completion in
            completions += 1
            if case .failure = completion { failures += 1 }
        }, receiveValue: { value in values += 1; receivedSleep = value.data.count; token = value.cleanupReceipt })
} else {
    subscription = YuchengCore.shared.getHealthSportHistory(startTimestamp: invalid ? 100 : 0, endTimestamp: 100, issueReceipt: true,
        sportConverter: YuchengSportDataConverter(), healthConverter: YuchengHealthDataConverter(),
        onHealth: { event in
            if event is YuchengHealthDataEvent { dataEvents += 1 }
            if event is YuchengHealthTimeOutEvent { timeoutEvents += 1 }
        }).sink(receiveCompletion: { completion in
            completions += 1
            if case .failure = completion { failures += 1 }
        }, receiveValue: { value in
            values += 1; receivedHealth = value.data.healthData.count; receivedSport = value.data.sportData.count; token = value.cleanupReceipt
        })
}
if scenario.hasSuffix("_cancel") {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.001) { subscription?.cancel() }
}
var earlyDeleteResult: Bool?
let earlyReply: (Result<Bool, Error>) -> Void = { earlyDeleteResult = try? $0.get() }
// Before pumping the main queue, no SDK callback can have completed this read.
if scenario.hasPrefix("sleep") { HistoryHost().deleteSleepData(cleanupReceipt: nil, completion: earlyReply) }
else { HistoryHost().deleteHealthSportData(cleanupReceipt: nil, completion: earlyReply) }
RunLoop.main.run(until: Date().addingTimeInterval(0.12))
func require(_ condition: Bool, _ message: String) {
    if !condition { print("FAIL: \(message); values=\(values), failures=\(failures), completions=\(completions), events=\(dataEvents), timeouts=\(timeoutEvents)"); exit(1) }
}
require(earlyDeleteResult == false && YCProduct.deleteCalls == 0, "active read blocks automatic SDK delete")
if scenario.hasSuffix("_cancel") {
    require(values == 0 && completions == 0 && dataEvents == 0 && timeoutEvents == 0, "cancel suppresses late results/events")
} else if (scenario.hasSuffix("_error") || scenario.hasSuffix("_timeout") || scenario.hasSuffix("_late") || invalid) && !scenario.contains("partial") {
    require(failures == 1 && completions == 1 && values == 0 && dataEvents == 0, "terminal error, no false empty/data")
} else {
    require(values == 1 && completions == 1 && failures == 0, "one success")
    let empty = scenario.hasSuffix("_empty") || scenario.hasSuffix("_no_record")
    if scenario.hasPrefix("sleep") {
        require(receivedSleep == (empty ? 0 : 1) && dataEvents == (empty ? 0 : 1), "sleep snapshot once")
    } else {
        require(receivedHealth == (empty || scenario.hasPrefix("sport_partial") ? 0 : 1), "health retained")
        require(receivedSport == (empty || scenario.hasPrefix("health_partial") ? 0 : 1), "sport retained")
        require(dataEvents == 1, "health event once")
    }
}

var deleteResults = 0
var deleted: Bool?
let onDelete: (Result<Bool, Error>) -> Void = { result in
    deleteResults += 1
    deleted = try? result.get()
}
if scenario.hasPrefix("sleep") { HistoryHost().deleteSleepData(cleanupReceipt: token, completion: onDelete) }
else { HistoryHost().deleteHealthSportData(cleanupReceipt: token, completion: onDelete) }
RunLoop.main.run(until: Date().addingTimeInterval(0.06))
let safe = !scenario.hasSuffix("_empty") && !scenario.hasSuffix("_no_record") && !scenario.contains("partial") && !scenario.hasSuffix("_error") && !scenario.hasSuffix("_timeout") && !scenario.hasSuffix("_late") && !scenario.hasSuffix("_cancel") && !invalid
require(deleteResults == 1 && deleted == safe, "delete reply once, only after complete history")
require(YCProduct.deleteCalls == (safe ? (scenario.hasPrefix("sleep") ? 1 : 2) : 0), "unsafe ack must not call SDK delete")

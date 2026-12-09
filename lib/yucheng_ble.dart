import 'package:yucheng_ble/src/yucheng_ble.g.dart';

import 'yucheng_ble_platform_interface.dart';

export 'src/yucheng_ble.g.dart'
    show YuchengSleepHistory, YuchengHealthSportHistory;

class YuchengBle {
  const YuchengBle();

  Future<List<YuchengDevice>> startScanDevices(double? scanTimeInSeconds) =>
      YuchengBlePlatform.instance.startScanDevices(scanTimeInSeconds);

  Future<bool> isDeviceConnected(YuchengDevice? device) =>
      YuchengBlePlatform.instance.isDeviceConnected(device);

  Future<bool> connect(YuchengDevice device, int? connectTimeInSeconds) =>
      YuchengBlePlatform.instance.connect(device, connectTimeInSeconds);

  Future<void> disconnect() => YuchengBlePlatform.instance.disconnect();

  /// If startTime == null:
  /// start time = now - 7 days
  /// If endTime == null:
  /// end time = next day
  Future<List<YuchengSleepData>> getSleepData({
    DateTime? startTime,
    DateTime? endTime,
  }) => YuchengBlePlatform.instance.getSleepData(
    startTimestamp: startTime?.millisecondsSinceEpoch,
    endTimestamp: endTime?.millisecondsSinceEpoch,
  );

  Future<YuchengSleepHistory> getSleepHistory({
    DateTime? startTime,
    DateTime? endTime,
  }) => YuchengBlePlatform.instance.getSleepHistory(
    startTimestamp: startTime?.millisecondsSinceEpoch,
    endTimestamp: endTime?.millisecondsSinceEpoch,
  );

  /// If startTime == null:
  /// start time = now - 7 days
  /// If endTime == null:
  /// end time = next day
  Future<YuchengHealthSportData> getHealthSportData({
    DateTime? startTime,
    DateTime? endTime,
  }) => YuchengBlePlatform.instance.getHealthSportData(
    startTimestamp: startTime?.millisecondsSinceEpoch,
    endTimestamp: endTime?.millisecondsSinceEpoch,
  );

  Future<YuchengHealthSportHistory> getHealthSportHistory({
    DateTime? startTime,
    DateTime? endTime,
  }) => YuchengBlePlatform.instance.getHealthSportHistory(
    startTimestamp: startTime?.millisecondsSinceEpoch,
    endTimestamp: endTime?.millisecondsSinceEpoch,
  );

  /// If startTime == null:
  /// start time = now - 7 days
  /// If endTime == null:
  /// end time = next day
  Future<YuchengAllData> getAllData({DateTime? startTime, DateTime? endTime}) =>
      YuchengBlePlatform.instance.getSleepHealthData(
        startTimestamp: startTime?.millisecondsSinceEpoch,
        endTimestamp: endTime?.millisecondsSinceEpoch,
      );

  Future<YuchengDevice?> getCurrentConnectedDevice() =>
      YuchengBlePlatform.instance.getCurrentConnectedDevice();

  Stream<YuchengDeviceEvent> devicesStream() =>
      YuchengBlePlatform.instance.devicesStream();

  Stream<YuchengSleepEvent> sleepDataStream() =>
      YuchengBlePlatform.instance.sleepDataStream();

  Stream<YuchengDeviceStateEvent> deviceStateStream() =>
      YuchengBlePlatform.instance.deviceStateStream();

  Stream<YuchengHealthEvent> healthDataStream() =>
      YuchengBlePlatform.instance.healthDataStream();

  Stream<YuchengAllEvent> allDataStream() =>
      YuchengBlePlatform.instance.allDataStream();

  Stream<YuchengUpdateEvent> updateDataStream() =>
      YuchengBlePlatform.instance.updateDataStream();

  Future<bool> reconnect(String? uuid, [int? reconnectTimeInSeconds]) =>
      uuid == null
      ? Future.value(false)
      : YuchengBlePlatform.instance.reconnect(uuid, reconnectTimeInSeconds);

  Future<YuchengDeviceSettings?> getDeviceSettings() =>
      YuchengBlePlatform.instance.getDeviceSettings();

  /// Передавать идентификатор только после подтверждения отправки этого чтения.
  Future<bool> deleteSleepData({String? cleanupReceipt}) => YuchengBlePlatform
      .instance
      .deleteSleepData(cleanupReceipt: cleanupReceipt);

  /// Передавать идентификатор только после подтверждения отправки этого чтения.
  Future<bool> deleteHealthSportData({String? cleanupReceipt}) =>
      YuchengBlePlatform.instance.deleteHealthSportData(
        cleanupReceipt: cleanupReceipt,
      );

  Future<bool> deleteAllData() => YuchengBlePlatform.instance.deleteAllData();

  Future<bool> resetToFactory() => YuchengBlePlatform.instance.resetToFactory();

  Future<bool> updateFirmware(YuchengDevice device, String pathToFile) =>
      YuchengBlePlatform.instance.updateFirmware(device, pathToFile);

  Future<int?> getHealthMonitorInterval() =>
      YuchengBlePlatform.instance.getHealthMonitorInterval();

  Future<bool> setHealthMonitorInterval(int interval) =>
      YuchengBlePlatform.instance.setHealthMonitorInterval(interval);

  Future<YuchengHealthSportData> getRealTimeHealthRecord() =>
      YuchengBlePlatform.instance.getRealTimeHealthRecord();

  Future<RealTimeBloodPressure?> startMeasurementBloodPressure() =>
      YuchengBlePlatform.instance.startMeasurementBloodPressure();

  Future<int?> startMeasurementHeart() =>
      YuchengBlePlatform.instance.startMeasurementHeart();

  Future<int?> startMeasurementBloodOxygen() =>
      YuchengBlePlatform.instance.startMeasurementBloodOxygen();

  Future<bool> stopMeasurementBloodOxygen() =>
      YuchengBlePlatform.instance.stopMeasurementBloodOxygen();

  Future<bool> stopMeasurementBloodPressure() =>
      YuchengBlePlatform.instance.stopMeasurementBloodPressure();

  Future<bool> stopMeasurementHeart() =>
      YuchengBlePlatform.instance.stopMeasurementHeart();

  Future<bool> calibrateBloodPressure(int sbp, int dbp) =>
      YuchengBlePlatform.instance.calibrateBloodPressure(sbp, dbp);

  /// Before use you MUST request and grant POST_NOTIFICATION permission,
  /// otherwise this don`t work
  Future<bool> turnOnBackgroundService(int delayInMinutes) =>
      YuchengBlePlatform.instance.turnOnBackgroundService(delayInMinutes);

  Future<bool> turnOffBackgroundService() =>
      YuchengBlePlatform.instance.turnOffBackgroundService();

  Future<bool> canLaunchBackgroundService() =>
      YuchengBlePlatform.instance.canLaunchBackgroundService();

  Future<void> setFlavor(String flavorName) =>
      YuchengBlePlatform.instance.setFlavor(flavorName);

  Future<void> setToken(YuchengToken? token) =>
      YuchengBlePlatform.instance.setToken(token);

  Future<YuchengToken?> getToken() => YuchengBlePlatform.instance.getToken();
}

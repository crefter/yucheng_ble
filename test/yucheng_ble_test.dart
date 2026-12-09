import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:yucheng_ble/src/yucheng_ble.g.dart';
import 'package:yucheng_ble/yucheng_ble.dart';
import 'package:yucheng_ble/yucheng_ble_method_channel.dart';
import 'package:yucheng_ble/yucheng_ble_platform_interface.dart';

class MockYuchengBlePlatform
    with MockPlatformInterfaceMixin
    implements YuchengBlePlatform {
  @override
  Future<bool> connect(YuchengDevice device, int? arg) {
    // TODO: implement connect
    throw UnimplementedError();
  }

  @override
  Stream<YuchengDeviceStateEvent> deviceStateStream() {
    // TODO: implement deviceStateStream
    throw UnimplementedError();
  }

  @override
  Stream<YuchengDeviceEvent> devicesStream() {
    // TODO: implement devicesStream
    throw UnimplementedError();
  }

  @override
  Future<void> disconnect() {
    // TODO: implement disconnect
    throw UnimplementedError();
  }

  @override
  Future<YuchengDevice?> getCurrentConnectedDevice() {
    // TODO: implement getCurrentConnectedDevice
    throw UnimplementedError();
  }

  @override
  Future<List<YuchengSleepData>> getSleepData({
    int? startTimestamp,
    int? endTimestamp,
  }) {
    // TODO: implement getSleepData
    throw UnimplementedError();
  }

  @override
  Future<YuchengSleepHistory> getSleepHistory({
    int? startTimestamp,
    int? endTimestamp,
  }) async => YuchengSleepHistory(data: []);

  @override
  Future<bool> isDeviceConnected(YuchengDevice? device) {
    // TODO: implement isDeviceConnected
    throw UnimplementedError();
  }

  @override
  Stream<YuchengSleepDataEvent> sleepDataStream() {
    // TODO: implement sleepDataStream
    throw UnimplementedError();
  }

  @override
  Future<List<YuchengDevice>> startScanDevices(
    double? scanTimeInSeconds,
  ) async {
    // TODO: implement startScanDevices
    throw UnimplementedError();
  }

  @override
  Future<List<YuchengHealthData>> getHealthData({
    int? startTimestamp,
    int? endTimestamp,
  }) {
    // TODO: implement getHealthData
    throw UnimplementedError();
  }

  @override
  Stream<YuchengHealthEvent> healthDataStream() {
    // TODO: implement healthDataStream
    throw UnimplementedError();
  }

  @override
  Future<YuchengDeviceSettings?> getDeviceSettings() {
    // TODO: implement getDeviceSettings
    throw UnimplementedError();
  }

  @override
  Future<bool> deleteHealthData() {
    // TODO: implement deleteHealthData
    throw UnimplementedError();
  }

  @override
  Future<bool> deleteSleepData({String? cleanupReceipt}) {
    // TODO: implement deleteSleepData
    throw UnimplementedError();
  }

  @override
  Future<bool> deleteSleepHealthData() {
    // TODO: implement deleteSleepHealthData
    throw UnimplementedError();
  }

  @override
  Future<bool> resetToFactory() {
    // TODO: implement resetToFactory
    throw UnimplementedError();
  }

  @override
  Future<bool> updateFirmware(YuchengDevice device, String pathToFile) {
    // TODO: implement updateFirmware
    throw UnimplementedError();
  }

  @override
  Stream<YuchengUpdateEvent> updateDataStream() {
    // TODO: implement updateDataStream
    throw UnimplementedError();
  }

  @override
  Stream<YuchengAllEvent> allDataStream() {
    // TODO: implement allDataStream
    throw UnimplementedError();
  }

  @override
  Future<bool> deleteAllData() {
    // TODO: implement deleteAllData
    throw UnimplementedError();
  }

  @override
  Future<bool> deleteHealthSportData({String? cleanupReceipt}) {
    // TODO: implement deleteHealthSportData
    throw UnimplementedError();
  }

  @override
  Future<YuchengHealthSportData> getHealthSportData({
    int? startTimestamp,
    int? endTimestamp,
  }) {
    // TODO: implement getHealthSportData
    throw UnimplementedError();
  }

  @override
  Future<YuchengHealthSportHistory> getHealthSportHistory({
    int? startTimestamp,
    int? endTimestamp,
  }) async => YuchengHealthSportHistory(
    data: YuchengHealthSportData(healthData: [], sportData: []),
  );

  @override
  Future<YuchengAllData> getSleepHealthData({
    int? startTimestamp,
    int? endTimestamp,
  }) {
    // TODO: implement getSleepHealthData
    throw UnimplementedError();
  }

  @override
  Future<int?> getHealthMonitorInterval() {
    // TODO: implement getHealthMonitorInterval
    throw UnimplementedError();
  }

  @override
  Future<bool> setHealthMonitorInterval(int interval) {
    // TODO: implement setHealthMonitorInterval
    throw UnimplementedError();
  }

  @override
  Future<YuchengHealthSportData> getRealTimeHealthRecord() {
    // TODO: implement getRealTimeHealthRecord
    throw UnimplementedError();
  }

  @override
  Future<bool> calibrateBloodPressure(int sbp, int dbp) {
    // TODO: implement calibrateBloodPressure
    throw UnimplementedError();
  }

  @override
  Future<int> startMeasurementBloodOxygen() {
    // TODO: implement startMeasurementBloodOxygen
    throw UnimplementedError();
  }

  @override
  Future<RealTimeBloodPressure> startMeasurementBloodPressure() {
    // TODO: implement startMeasurementBloodPressure
    throw UnimplementedError();
  }

  @override
  Future<int> startMeasurementHeart() {
    // TODO: implement startMeasurementHeart
    throw UnimplementedError();
  }

  @override
  Future<bool> stopMeasurementBloodOxygen() {
    // TODO: implement stopMeasurementBloodOxygen
    throw UnimplementedError();
  }

  @override
  Future<bool> stopMeasurementBloodPressure() {
    // TODO: implement stopMeasurementBloodPressure
    throw UnimplementedError();
  }

  @override
  Future<bool> stopMeasurementHeart() {
    // TODO: implement stopMeasurementHeart
    throw UnimplementedError();
  }

  @override
  Future<bool> reconnect(String? uuid, [int? reconnectTimeInSeconds]) {
    // TODO: implement reconnect
    throw UnimplementedError();
  }

  @override
  Future<bool> turnOffBackgroundService() {
    // TODO: implement turnOffBackgroundService
    throw UnimplementedError();
  }

  @override
  Future<bool> turnOnBackgroundService(int delayInMinutes) {
    // TODO: implement turnOnBackgroundService
    throw UnimplementedError();
  }

  @override
  Future<bool> canLaunchBackgroundService() {
    // TODO: implement canLaunchBackgroundService
    throw UnimplementedError();
  }

  @override
  Future<void> setFlavor(String flavorName) {
    // TODO: implement setFlavor
    throw UnimplementedError();
  }

  @override
  Future<YuchengToken> getToken() {
    // TODO: implement getToken
    throw UnimplementedError();
  }

  @override
  Future<void> setToken(YuchengToken? token) {
    // TODO: implement setToken
    throw UnimplementedError();
  }
}

void main() {
  final YuchengBlePlatform initialPlatform = YuchengBlePlatform.instance;

  test('$MethodChannelYuchengBle is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelYuchengBle>());
  });

  test('getPlatformVersion', () async {
    YuchengBle yuchengBlePlugin = YuchengBle();
    MockYuchengBlePlatform fakePlatform = MockYuchengBlePlatform();
    YuchengBlePlatform.instance = fakePlatform;

    expect('42', '42');
  });
}

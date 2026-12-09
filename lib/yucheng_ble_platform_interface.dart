import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:yucheng_ble/src/yucheng_ble.g.dart';

import 'yucheng_ble_method_channel.dart';

abstract class YuchengBlePlatform extends PlatformInterface {
  /// Constructs a YuchengBlePlatform.
  YuchengBlePlatform() : super(token: _token);

  static final Object _token = Object();

  static YuchengBlePlatform _instance = MethodChannelYuchengBle();

  /// The default instance of [YuchengBlePlatform] to use.
  ///
  /// Defaults to [MethodChannelYuchengBle].
  static YuchengBlePlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [YuchengBlePlatform] when
  /// they register themselves.
  static set instance(YuchengBlePlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<List<YuchengDevice>> startScanDevices(double? scanTimeInSeconds) {
    throw UnimplementedError('startScanDevices has not been implemented.');
  }

  Future<bool> isDeviceConnected(YuchengDevice? device) {
    throw UnimplementedError('isDeviceConnected has not been implemented.');
  }

  Future<bool> connect(YuchengDevice device, int? connectTimeInSeconds) {
    throw UnimplementedError('connect has not been implemented.');
  }

  Future<void> disconnect() {
    throw UnimplementedError('disconnect has not been implemented.');
  }

  Future<List<YuchengSleepData>> getSleepData({
    int? startTimestamp,
    int? endTimestamp,
  }) {
    throw UnimplementedError('getSleepData has not been implemented.');
  }

  Future<YuchengSleepHistory> getSleepHistory({
    int? startTimestamp,
    int? endTimestamp,
  }) async {
    return YuchengSleepHistory(
      data: await getSleepData(
        startTimestamp: startTimestamp,
        endTimestamp: endTimestamp,
      ),
    );
  }

  Future<YuchengHealthSportData> getHealthSportData({
    int? startTimestamp,
    int? endTimestamp,
  }) {
    throw UnimplementedError('getHealthData has not been implemented.');
  }

  Future<YuchengHealthSportHistory> getHealthSportHistory({
    int? startTimestamp,
    int? endTimestamp,
  }) async {
    return YuchengHealthSportHistory(
      data: await getHealthSportData(
        startTimestamp: startTimestamp,
        endTimestamp: endTimestamp,
      ),
    );
  }

  Future<YuchengAllData> getSleepHealthData({
    int? startTimestamp,
    int? endTimestamp,
  }) {
    throw UnimplementedError('getSleepHealthData has not been implemented.');
  }

  Future<YuchengDevice?> getCurrentConnectedDevice() {
    throw UnimplementedError(
      'getCurrentConnectedDevice has not been implemented.',
    );
  }

  Stream<YuchengDeviceEvent> devicesStream() {
    throw UnimplementedError('devices has not been implemented.');
  }

  Stream<YuchengSleepEvent> sleepDataStream() {
    throw UnimplementedError('sleepData has not been implemented.');
  }

  Stream<YuchengDeviceStateEvent> deviceStateStream() {
    throw UnimplementedError('deviceState has not been implemented.');
  }

  Stream<YuchengHealthEvent> healthDataStream() {
    throw UnimplementedError('healthData has not been implemented.');
  }

  Stream<YuchengAllEvent> allDataStream() {
    throw UnimplementedError('sleepHealthData has not been implemented.');
  }

  Stream<YuchengUpdateEvent> updateDataStream() {
    throw UnimplementedError('updateData has not been implemented.');
  }

  Future<bool> reconnect(String? uuid, [int? reconnectTimeInSeconds]) {
    throw UnimplementedError('reconnect has not been implemented.');
  }

  Future<YuchengDeviceSettings?> getDeviceSettings() {
    throw UnimplementedError('getDeviceSettings has not been implemented.');
  }

  Future<bool> deleteSleepData({String? cleanupReceipt}) {
    throw UnimplementedError('deleteSleepData has not been implemented.');
  }

  Future<bool> deleteHealthSportData({String? cleanupReceipt}) {
    throw UnimplementedError('deleteHealthData has not been implemented.');
  }

  Future<bool> deleteAllData() {
    throw UnimplementedError('deleteSleepHealthData has not been implemented.');
  }

  Future<bool> resetToFactory() {
    throw UnimplementedError('resetToFactory has not been implemented.');
  }

  Future<bool> updateFirmware(YuchengDevice device, String pathToFile) {
    throw UnimplementedError('updateFirmware has not been implemented.');
  }

  Future<int?> getHealthMonitorInterval() {
    throw UnimplementedError(
      'getHealthMonitorInterval has not been implemented.',
    );
  }

  Future<bool> setHealthMonitorInterval(int interval) {
    throw UnimplementedError(
      'setHealthMonitorInterval has not been implemented.',
    );
  }

  Future<YuchengHealthSportData> getRealTimeHealthRecord() {
    throw UnimplementedError(
      'getRealTimeHealthRecord has not been implemented.',
    );
  }

  Future<int?> startMeasurementBloodOxygen() {
    throw UnimplementedError(
      'startMeasurementBloodOxygen has not been implemented.',
    );
  }

  Future<int?> startMeasurementHeart() {
    throw UnimplementedError('startMeasurementHeart has not been implemented.');
  }

  Future<RealTimeBloodPressure?> startMeasurementBloodPressure() {
    throw UnimplementedError(
      'startMeasurementBloodPressure has not been implemented.',
    );
  }

  Future<bool> stopMeasurementBloodOxygen() {
    throw UnimplementedError(
      'stopMeasurementBloodOxygen has not been implemented.',
    );
  }

  Future<bool> stopMeasurementBloodPressure() {
    throw UnimplementedError(
      'stopMeasurementBloodOxygen has not been implemented.',
    );
  }

  Future<bool> stopMeasurementHeart() {
    throw UnimplementedError(
      'stopMeasurementBloodOxygen has not been implemented.',
    );
  }

  Future<bool> calibrateBloodPressure(int sbp, int dbp) {
    throw UnimplementedError(
      'calibrateBloodPressure has not been implemented.',
    );
  }

  Future<bool> turnOnBackgroundService(int delayInMinutes) {
    throw UnimplementedError(
      'turnOnBackgroundService has not been implemented.',
    );
  }

  Future<bool> turnOffBackgroundService() {
    throw UnimplementedError(
      'turnOffBackgroundService has not been implemented.',
    );
  }

  Future<bool> canLaunchBackgroundService() {
    throw UnimplementedError(
      'canLaunchBackgroundService has not been implemented.',
    );
  }

  Future<void> setFlavor(String flavorName) {
    throw UnimplementedError('setFlavor has not been implemented.');
  }

  Future<void> setToken(YuchengToken? token) {
    throw UnimplementedError('setFlavor has not been implemented.');
  }

  Future<YuchengToken?> getToken() {
    throw UnimplementedError('setFlavor has not been implemented.');
  }
}

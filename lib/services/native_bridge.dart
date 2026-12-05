import 'package:flutter/services.dart';

class NativeBridge {
  static const _channel = MethodChannel('com.onicore/native');
  static Future<Map<String,dynamic>> deviceInfo() async => Map<String,dynamic>.from(await _channel.invokeMethod('deviceInfo') ?? {});
  static Future<List<Map<String,dynamic>>> installedApps() async {
    final result = await _channel.invokeMethod<List<dynamic>>('installedApps') ?? const [];
    return result.map((e) => Map<String,dynamic>.from(e as Map)).toList();
  }
  static Future<bool> removePackage(String packageName) async => (await _channel.invokeMethod<bool>('removePackage', {'packageName': packageName})) ?? false;
  static Future<bool> restorePackage(String packageName) async => (await _channel.invokeMethod<bool>('restorePackage', {'packageName': packageName})) ?? false;
  static Future<bool> openSetting(String key) async => (await _channel.invokeMethod<bool>('openSetting', {'key':key})) ?? false;
  static Future<bool> restartSystemUI() async => (await _channel.invokeMethod<bool>('restartSystemUI')) ?? false;
  static Future<String> shizukuStatus() async => await _channel.invokeMethod<String>('shizukuStatus') ?? 'unavailable';
  static Future<bool> requestShizuku() async => await _channel.invokeMethod<bool>('requestShizuku') ?? false;
  static Future<bool> checkRoot() async => await _channel.invokeMethod<bool>('checkRoot') ?? false;
  static Future<bool> requestRoot() async => await _channel.invokeMethod<bool>('requestRoot') ?? false;
}

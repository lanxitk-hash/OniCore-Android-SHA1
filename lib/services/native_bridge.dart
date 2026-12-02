import 'package:flutter/services.dart';

class NativeBridge {
  static const _channel = MethodChannel('com.onicore/native');
  static Future<Map<String,dynamic>> deviceInfo() async => Map<String,dynamic>.from(await _channel.invokeMethod('deviceInfo') ?? {});
  static Future<bool> openSetting(String key) async => (await _channel.invokeMethod<bool>('openSetting', {'key':key})) ?? false;
  static Future<String> shizukuStatus() async => await _channel.invokeMethod<String>('shizukuStatus') ?? 'unavailable';
  static Future<bool> requestShizuku() async => await _channel.invokeMethod<bool>('requestShizuku') ?? false;
  static Future<bool> checkRoot() async => await _channel.invokeMethod<bool>('checkRoot') ?? false;
  static Future<bool> requestRoot() async => await _channel.invokeMethod<bool>('requestRoot') ?? false;
}

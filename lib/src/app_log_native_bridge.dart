import 'package:flutter/services.dart';

class AppLogNativeBridge {
  AppLogNativeBridge._();

  static const MethodChannel channel = MethodChannel('app_log_kit');

  static Future<void> installAndroidCollectors({
    required bool collectNativeCrashes,
    required bool collectProcessExits,
  }) {
    return channel.invokeMethod<void>('installAndroidCollectors', {
      'collectNativeCrashes': collectNativeCrashes,
      'collectProcessExits': collectProcessExits,
    });
  }

  static Future<void> installIosCollectors({
    required bool collectUncaughtExceptions,
    required bool collectMetricKitDiagnostics,
  }) {
    return channel.invokeMethod<void>('installIosCollectors', {
      'collectUncaughtExceptions': collectUncaughtExceptions,
      'collectMetricKitDiagnostics': collectMetricKitDiagnostics,
    });
  }
}

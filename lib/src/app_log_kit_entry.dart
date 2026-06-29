import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'app_log.dart';
import 'app_log_scope.dart';

class AppLogKit {
  AppLogKit._();

  static TransitionBuilder builder({
    bool enabled = !kReleaseMode,
    bool collectAndroidNativeCrashes = true,
    bool collectAndroidProcessExits = true,
    bool collectIosUncaughtExceptions = true,
    bool collectIosMetricKitDiagnostics = true,
  }) {
    return (context, child) {
      return AppLogScope(
        enabled: enabled,
        collectAndroidNativeCrashes: collectAndroidNativeCrashes,
        collectAndroidProcessExits: collectAndroidProcessExits,
        collectIosUncaughtExceptions: collectIosUncaughtExceptions,
        collectIosMetricKitDiagnostics: collectIosMetricKitDiagnostics,
        child: child ?? const SizedBox.shrink(),
      );
    };
  }

  static Future<void> logInfo(
    String message, {
    String? tag,
    Map<String, dynamic>? extra,
  }) {
    return AppLog.info(message, tag: tag, extra: extra);
  }

  static Future<void> logError(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? extra,
  }) {
    return AppLog.error(
      message,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
      extra: extra,
    );
  }
}

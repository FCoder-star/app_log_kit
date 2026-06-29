import 'dart:io';
import 'dart:ui';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:uuid/uuid.dart';

import 'app_log_record.dart';
import 'app_log_store.dart';
import 'app_log_native_bridge.dart';

class AppLog {
  AppLog._();

  static final GlobalKey<NavigatorState> defaultNavigatorKey =
      GlobalKey<NavigatorState>();

  static GlobalKey<NavigatorState> _navigatorKey = defaultNavigatorKey;
  static AppLogStore _store = AppLogStore();
  static bool _enabled = true;
  static bool _initialized = false;
  static Map<String, dynamic>? _appInfo;
  static Map<String, dynamic>? _deviceInfo;
  static FlutterExceptionHandler? _previousFlutterErrorHandler;
  static ErrorCallback? _previousPlatformErrorHandler;

  static GlobalKey<NavigatorState> get navigatorKey => _navigatorKey;

  static Future<void> init({
    bool enabled = true,
    AppLogStore? store,
    GlobalKey<NavigatorState>? navigatorKey,
    bool collectAndroidNativeCrashes = true,
    bool collectAndroidProcessExits = true,
    bool collectIosUncaughtExceptions = true,
    bool collectIosMetricKitDiagnostics = true,
  }) async {
    _enabled = enabled;
    if (store != null) _store = store;
    if (navigatorKey != null) _navigatorKey = navigatorKey;
    if (!_enabled) return;

    try {
      await _store.directory;
    } catch (_) {
      _enabled = false;
      return;
    }
    _initialized = true;

    await _loadContextInfo();
    await _installAndroidCollectors(
      collectAndroidNativeCrashes: collectAndroidNativeCrashes,
      collectAndroidProcessExits: collectAndroidProcessExits,
    );
    await _installIosCollectors(
      collectIosUncaughtExceptions: collectIosUncaughtExceptions,
      collectIosMetricKitDiagnostics: collectIosMetricKitDiagnostics,
    );

    _previousFlutterErrorHandler ??= FlutterError.onError;
    FlutterError.onError = (details) {
      fatal(
        'FlutterError',
        error: details.exception,
        stackTrace: details.stack,
        extra: <String, dynamic>{
          if (details.library != null) 'library': details.library,
          if (details.context != null)
            'context': details.context!.toDescription(),
        },
      );
      final previous = _previousFlutterErrorHandler;
      if (previous != null && previous != FlutterError.onError) {
        previous(details);
      } else {
        FlutterError.presentError(details);
      }
    };

    _previousPlatformErrorHandler ??= PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      fatal('PlatformDispatcher error', error: error, stackTrace: stack);
      final previous = _previousPlatformErrorHandler;
      if (previous != null && previous != PlatformDispatcher.instance.onError) {
        return previous(error, stack);
      }
      return true;
    };
  }

  static bool get initialized => _initialized;

  static R? runGuarded<R>(R Function() body) {
    return body();
  }

  static Future<void> debug(
    String message, {
    String? tag,
    Map<String, dynamic>? extra,
  }) {
    return _write(AppLogLevel.debug, message, tag: tag, extra: extra);
  }

  static Future<void> info(
    String message, {
    String? tag,
    Map<String, dynamic>? extra,
  }) {
    return _write(AppLogLevel.info, message, tag: tag, extra: extra);
  }

  static Future<void> warning(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? extra,
  }) {
    return _write(
      AppLogLevel.warning,
      message,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
      extra: extra,
    );
  }

  static Future<void> error(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? extra,
  }) {
    return _write(
      AppLogLevel.error,
      message,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
      extra: extra,
    );
  }

  static Future<void> fatal(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? extra,
  }) {
    return _write(
      AppLogLevel.fatal,
      message,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
      extra: extra,
    );
  }

  static Future<List<AppLogRecord>> readAll() {
    return _store.readAll();
  }

  static Future<void> clear() {
    return _store.clear();
  }

  static Future<void> _write(
    AppLogLevel level,
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? extra,
  }) async {
    if (!_enabled) return;

    try {
      final now = DateTime.now();
      final record = AppLogRecord(
        id: '${now.millisecondsSinceEpoch}_${const Uuid().v4()}',
        level: level,
        message: message,
        timestamp: now,
        tag: tag,
        error: error?.toString(),
        stackTrace: stackTrace?.toString(),
        extra: _sanitizeMap(extra),
        app: _appInfo,
        device: _deviceInfo,
      );

      await _store.write(record);
    } catch (_) {
      // Logging must never make the host application fail.
    }
  }

  static Future<void> _loadContextInfo() async {
    try {
      final package = await PackageInfo.fromPlatform();
      _appInfo = <String, dynamic>{
        'appName': package.appName,
        'packageName': package.packageName,
        'version': package.version,
        'buildNumber': package.buildNumber,
      };
    } catch (_) {
      _appInfo = null;
    }

    try {
      final plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final info = await plugin.androidInfo;
        _deviceInfo = <String, dynamic>{
          'platform': 'android',
          'manufacturer': info.manufacturer,
          'brand': info.brand,
          'model': info.model,
          'device': info.device,
          'sdkInt': info.version.sdkInt,
          'release': info.version.release,
          'supportedAbis': info.supportedAbis,
        };
      } else if (Platform.isIOS) {
        final info = await plugin.iosInfo;
        _deviceInfo = <String, dynamic>{
          'platform': 'ios',
          'name': info.name,
          'model': info.model,
          'systemName': info.systemName,
          'systemVersion': info.systemVersion,
        };
      } else {
        _deviceInfo = <String, dynamic>{
          'platform': Platform.operatingSystem,
          'version': Platform.operatingSystemVersion,
        };
      }
    } catch (_) {
      _deviceInfo = null;
    }
  }

  static Future<void> _installAndroidCollectors({
    required bool collectAndroidNativeCrashes,
    required bool collectAndroidProcessExits,
  }) async {
    if (!Platform.isAndroid) return;
    if (!collectAndroidNativeCrashes && !collectAndroidProcessExits) return;

    try {
      await AppLogNativeBridge.installAndroidCollectors(
        collectNativeCrashes: collectAndroidNativeCrashes,
        collectProcessExits: collectAndroidProcessExits,
      );
    } catch (_) {
      // Native collection is best-effort and must not block app startup.
    }
  }

  static Future<void> _installIosCollectors({
    required bool collectIosUncaughtExceptions,
    required bool collectIosMetricKitDiagnostics,
  }) async {
    if (!Platform.isIOS) return;
    if (!collectIosUncaughtExceptions && !collectIosMetricKitDiagnostics) {
      return;
    }

    try {
      await AppLogNativeBridge.installIosCollectors(
        collectUncaughtExceptions: collectIosUncaughtExceptions,
        collectMetricKitDiagnostics: collectIosMetricKitDiagnostics,
      );
    } catch (_) {
      // Native collection is best-effort and must not block app startup.
    }
  }

  static Map<String, dynamic>? _sanitizeMap(Map<String, dynamic>? value) {
    if (value == null) return null;
    return Map<String, dynamic>.fromEntries(
      value.entries.map(
        (entry) => MapEntry(entry.key, _sanitizeJsonValue(entry.value)),
      ),
    );
  }

  static Object? _sanitizeJsonValue(Object? value) {
    if (value == null || value is num || value is bool || value is String) {
      return value;
    }
    if (value is DateTime) {
      return value.toString();
    }
    if (value is Iterable) {
      return value.map(_sanitizeJsonValue).toList();
    }
    if (value is Map) {
      return value.map(
        (key, item) => MapEntry(key.toString(), _sanitizeJsonValue(item)),
      );
    }
    return value.toString();
  }
}

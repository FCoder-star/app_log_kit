# app_log_kit

[中文文档](README.md) | English

`app_log_kit` is a low-intrusion Flutter local JSON logger with Dart/Flutter error capture, Android Java/Kotlin crash capture, Android process-exit diagnostics, iOS ObjC exception capture, iOS MetricKit diagnostics, and an in-app floating log viewer.

## Goal

The integration goal is: **easy to remove before release**.

The host app only needs:

1. Add the package dependency in `pubspec.yaml`.
2. Add one line to `MaterialApp.builder`: `AppLogKit.builder()`.

To remove it before release:

1. Remove the `app_log_kit` dependency.
2. Remove `builder: AppLogKit.builder()`.
3. Remove `import 'package:app_log_kit/app_log_kit.dart';`.

No `navigatorKey`, no `main()` change, no `AppLog.init()`, and no `runGuarded()`.

## Features

- Manual `debug`, `info`, `warning`, `error`, and `fatal` logs.
- Automatic `FlutterError.onError` capture.
- Automatic `PlatformDispatcher.instance.onError` capture.
- Android Java/Kotlin uncaught exception capture through a Kotlin plugin, including:
  - `NullPointerException`
  - `IndexOutOfBoundsException`
  - `OutOfMemoryError`
- Best-effort Android 11+ process-exit diagnostics through `ApplicationExitInfo`, including:
  - crash
  - ANR
  - low memory
  - native crash exit reason
- iOS collectors installed automatically by the Swift plugin:
  - `NSSetUncaughtExceptionHandler` records uncaught `NSException` data.
  - `MetricKit` records system-delivered diagnostic payloads.
- One local JSON file per log record.
- Draggable in-app floating log button.
- In-app log list and detail pages.
- One-tap copy on the log detail page.

## Not Included

- No Crashlytics, Sentry, or Bugly integration.
- No NDK signal handler.
- No iOS Mach exception handler, signal handler, or minidump.
- No log upload.
- No encryption, compression, or masking.
- Does not take over the host app navigator.

## Install

```yaml
dependencies:
  app_log_kit:
    path: /Users/admin/Desktop/SKILL/app_log_kit
```

Then run:

```bash
flutter pub get
```

## Minimal Integration

```dart
import 'package:app_log_kit/app_log_kit.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      builder: AppLogKit.builder(),
      home: const HomePage(),
    );
  }
}
```

If the host app already has `MaterialApp.builder`, wrap its existing `child`:

```dart
MaterialApp(
  builder: (context, child) {
    final appLogBuilder = AppLogKit.builder();
    final app = appLogBuilder(context, child);

    // Keep your existing builder wrappers here.
    return app;
  },
)
```

By default, the package is enabled only outside release mode:

```dart
builder: AppLogKit.builder(),
```

To force it on or off for a specific build:

```dart
builder: AppLogKit.builder(enabled: true),
```

You can also disable individual native collectors:

```dart
builder: AppLogKit.builder(
  collectAndroidNativeCrashes: true,
  collectAndroidProcessExits: true,
  collectIosUncaughtExceptions: true,
  collectIosMetricKitDiagnostics: true,
),
```

## Manual Logs

```dart
AppLog.info('Entered home page', tag: 'home');
```

```dart
try {
  await loadUser();
} catch (error, stackTrace) {
  await AppLog.error(
    'Load user failed',
    tag: 'user',
    error: error,
    stackTrace: stackTrace,
    extra: {
      'userId': '123',
    },
  );
}
```

## Log File Location

Logs are written to:

```text
ApplicationDocumentsDirectory/app_logs/*.json
```

On Android and iOS, Dart-side logs and native-side logs are written to the same logical directory whenever possible. The in-app list reads directly from this directory.

On Android, Dart and Kotlin native logs share the same directory:

```text
<PathUtils.getDataDirectory(context)>/app_logs/*.json
```

Common debug-device form:

```text
/data/user/0/<package-name>/app_flutter/app_logs/*.json
```

Inspect with adb:

```bash
adb shell run-as <package-name> ls app_flutter/app_logs
adb shell run-as <package-name> cat app_flutter/app_logs/<log-file>.json
```

On iOS, Dart and Swift native logs share the same directory:

```text
<Application Documents>/app_logs/*.json
```

Common simulator path form:

```text
~/Library/Developer/CoreSimulator/Devices/<device-id>/data/Containers/Data/Application/<app-id>/Documents/app_logs/*.json
```

`android_process_exit` logs include the Android system exit reason in `extra`:

```json
{
  "reason": 4,
  "reasonText": "android_crash",
  "reasonConstant": "REASON_CRASH",
  "reasonMeaningZh": "Java/Kotlin 未捕获异常导致进程崩溃",
  "reasonMeaningEn": "The process crashed because of an uncaught Java/Kotlin exception."
}
```

Example `ios_exception` fields:

```json
{
  "tag": "ios_exception",
  "message": "NSException",
  "error": "NSInvalidArgumentException: reason text",
  "extra": {
    "type": "ios_uncaught_exception",
    "exceptionName": "NSInvalidArgumentException",
    "reason": "reason text",
    "thread": "main"
  }
}
```

Example `ios_metric_diagnostic` fields:

```json
{
  "tag": "ios_metric_diagnostic",
  "message": "MetricKit diagnostic payload",
  "extra": {
    "type": "ios_metric_diagnostic",
    "timeStampBegin": "2026-06-24T00:00:00.000Z",
    "timeStampEnd": "2026-06-25T00:00:00.000Z",
    "diagnosticCounts": {
      "crashDiagnostics": 1,
      "hangDiagnostics": 0
    },
    "metricKitPayload": {}
  }
}
```

Note: `MetricKit` is not a real-time crash callback. The system delivers diagnostic payloads later, usually when the app runs again and delivery conditions are met, so an iOS crash may not produce a MetricKit log immediately in the same launch.

## Example

The example app is in:

```text
example/
```

Run:

```bash
cd example
flutter run
```

The example includes buttons for:

- Dart info logs
- Caught Dart errors
- Uncaught Dart errors
- Android index out of bounds crash
- Android null pointer crash
- Android OOM crash

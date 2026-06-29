# app_log_kit example

This example verifies `app_log_kit` integration with a minimal Android Flutter app.

## What It Covers

- Dart manual info logs.
- Caught Dart error logs.
- Uncaught Dart error capture.
- Android Kotlin `IndexOutOfBoundsException` crash trigger.
- Android Kotlin `OutOfMemoryError` crash trigger.
- The in-app floating log button and local JSON log list.

## Run

```bash
cd example
flutter pub get
flutter run
```

Tap the floating black log button to open the local JSON log list.

## Log File Location

The package writes logs to:

```text
ApplicationDocumentsDirectory/app_logs/*.json
```

On Android, both Dart and Kotlin native crash logs are written to:

```text
<PathUtils.getDataDirectory(context)>/app_logs/*.json
```

Common debug-device form:

```text
/data/user/0/<package-name>/app_flutter/app_logs/*.json
```

For this example app, inspect logs with:

```bash
adb shell run-as com.example.simple ls app_flutter/app_logs
adb shell run-as com.example.simple cat app_flutter/app_logs/<log-file>.json
```

If you tap one of the Android crash buttons, the app process will crash by design. Reopen the app, then use the floating log button to view the captured JSON file.

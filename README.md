# app_log_kit

中文文档 | [English](README_EN.md)

`app_log_kit` 是一个低侵入 Flutter 本地 JSON 日志组件，支持 Dart/Flutter 异常、Android Java/Kotlin 原生崩溃、Android 进程退出原因补采、iOS ObjC exception 和 MetricKit 系统诊断，以及应用内悬浮日志入口。

## 目标

这个包的接入目标是：**上线前可以一键删除集成**。

主项目只需要：

1. `pubspec.yaml` 增加依赖。
2. `MaterialApp.builder` 加一行 `AppLogKit.builder()`。

上线前删除时：

1. 删除 `pubspec.yaml` 里的 `app_log_kit` 依赖。
2. 删除 `MaterialApp.builder: AppLogKit.builder()` 这一行。
3. 删除 `import 'package:app_log_kit/app_log_kit.dart';`。

不需要改 `navigatorKey`，不需要改 `main()`，不需要 `AppLog.init()`，不需要 `runGuarded()`。

## 功能

- 手动记录 `debug`、`info`、`warning`、`error`、`fatal` 日志。
- 自动捕获 `FlutterError.onError`。
- 自动捕获 `PlatformDispatcher.instance.onError`。
- Android 侧通过 Kotlin 插件捕获 Java/Kotlin 未捕获异常，例如：
  - `NullPointerException`
  - `IndexOutOfBoundsException`
  - `OutOfMemoryError`
- Android 11+ 通过 `ApplicationExitInfo` 尽力补采：
  - crash
  - ANR
  - low memory
  - native crash 退出原因
- iOS 侧通过 Swift 插件自动安装采集器：
  - `NSSetUncaughtExceptionHandler` 记录未捕获 `NSException`。
  - `MetricKit` 记录系统延迟投递的 diagnostic payload。
- 每条日志写成一个本地 JSON 文件。
- 应用内显示可拖动悬浮按钮。
- 点击悬浮按钮查看日志列表和日志详情。
- 日志详情页提供一键复制。

## 不做什么

- 不接入 Crashlytics、Sentry、Bugly。
- 不做 NDK signal handler。
- 不做 iOS Mach exception、signal handler 或 minidump。
- 不上传日志到服务器。
- 不做日志加密、压缩、脱敏。
- 不接管主项目 navigator。

## 安装

```yaml
dependencies:
  app_log_kit:
    path: /Users/admin/Desktop/SKILL/app_log_kit
```

然后执行：

```bash
flutter pub get
```

## 最简接入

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

如果你的 `MaterialApp.builder` 已经有逻辑，把原来的 `child` 包进去：

```dart
MaterialApp(
  builder: (context, child) {
    final appLogBuilder = AppLogKit.builder();
    final app = appLogBuilder(context, child);

    // 这里继续放你原来的 builder 包装逻辑。
    return app;
  },
)
```

默认只在非 release 模式启用：

```dart
builder: AppLogKit.builder(),
```

如果你需要在某个构建里强制打开或关闭：

```dart
builder: AppLogKit.builder(enabled: true),
```

也可以单独关闭某类原生采集：

```dart
builder: AppLogKit.builder(
  collectAndroidNativeCrashes: true,
  collectAndroidProcessExits: true,
  collectIosUncaughtExceptions: true,
  collectIosMetricKitDiagnostics: true,
),
```

## 手动写日志

```dart
AppLog.info('进入首页', tag: 'home');
```

```dart
try {
  await loadUser();
} catch (error, stackTrace) {
  await AppLog.error(
    '加载用户失败',
    tag: 'user',
    error: error,
    stackTrace: stackTrace,
    extra: {
      'userId': '123',
    },
  );
}
```

## 日志文件路径

日志文件写入：

```text
ApplicationDocumentsDirectory/app_logs/*.json
```

Android 和 iOS 都会尽量让 Dart 侧与原生侧写入同一个逻辑目录，日志列表页会直接读取这个目录。

Android 上 Dart 和 Kotlin 原生侧写入同一个目录：

```text
<PathUtils.getDataDirectory(context)>/app_logs/*.json
```

常见调试路径：

```text
/data/user/0/<package-name>/app_flutter/app_logs/*.json
```

adb 查看：

```bash
adb shell run-as <package-name> ls app_flutter/app_logs
adb shell run-as <package-name> cat app_flutter/app_logs/<log-file>.json
```

iOS 上 Dart 和 Swift 原生侧写入同一个目录：

```text
<Application Documents>/app_logs/*.json
```

常见模拟器路径形态：

```text
~/Library/Developer/CoreSimulator/Devices/<device-id>/data/Containers/Data/Application/<app-id>/Documents/app_logs/*.json
```

`android_process_exit` 日志会把 Android 系统退出原因写到 `extra` 中：

```json
{
  "reason": 4,
  "reasonText": "android_crash",
  "reasonConstant": "REASON_CRASH",
  "reasonMeaningZh": "Java/Kotlin 未捕获异常导致进程崩溃",
  "reasonMeaningEn": "The process crashed because of an uncaught Java/Kotlin exception."
}
```

iOS `ios_exception` 日志示例字段：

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

iOS `ios_metric_diagnostic` 日志示例字段：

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

注意：`MetricKit` 不是实时崩溃回调。它由系统在后续应用运行时按条件投递，通常覆盖上一段使用周期的诊断数据，所以一次 iOS crash 不一定会在本次启动立刻出现对应的 MetricKit 日志。

## 示例

示例工程在：

```text
example/
```

运行：

```bash
cd example
flutter run
```

示例里包含按钮用于验证：

- 普通 Dart 日志
- 捕获的 Dart 异常
- 未捕获 Dart 异常
- Android 下标越界崩溃
- Android 空指针崩溃
- Android OOM 崩溃

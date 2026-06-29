import 'dart:io';

import 'package:app_log_kit/app_log_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppLogRecord round trips JSON data', () {
    final record = AppLogRecord(
      id: 'log-1',
      level: AppLogLevel.error,
      message: 'request failed',
      timestamp: DateTime.utc(2026, 6, 23, 10, 30),
      tag: 'api',
      error: 'SocketException',
      stackTrace: 'stack',
      extra: {'path': '/users'},
      app: {'version': '1.0.0'},
      device: {'platform': 'android'},
    );

    final decoded = AppLogRecord.fromJson(record.toJson());

    expect(decoded.id, 'log-1');
    expect(decoded.level, AppLogLevel.error);
    expect(decoded.message, 'request failed');
    expect(decoded.tag, 'api');
    expect(decoded.extra, {'path': '/users'});
    expect(decoded.app, {'version': '1.0.0'});
    expect(decoded.device, {'platform': 'android'});
  });

  test('AppLogStore writes JSON files and reads them newest first', () async {
    final directory = await Directory.systemTemp.createTemp(
      'app_log_kit_test_',
    );
    addTearDown(() => directory.delete(recursive: true));

    final store = AppLogStore(directory: directory);

    await store.write(
      AppLogRecord(
        id: 'old',
        level: AppLogLevel.info,
        message: 'old message',
        timestamp: DateTime.utc(2026, 6, 23, 8),
      ),
    );
    await store.write(
      AppLogRecord(
        id: 'new',
        level: AppLogLevel.warning,
        message: 'new message',
        timestamp: DateTime.utc(2026, 6, 23, 9),
      ),
    );

    final records = await store.readAll();

    expect(records.map((record) => record.id), ['new', 'old']);
    expect(File('${directory.path}/old.json').existsSync(), isTrue);
    expect(File('${directory.path}/new.json').existsSync(), isTrue);
  });

  test('AppLogStore enforces max file retention', () async {
    final directory = await Directory.systemTemp.createTemp(
      'app_log_kit_retention_test_',
    );
    addTearDown(() => directory.delete(recursive: true));

    final store = AppLogStore(directory: directory, maxFiles: 2);

    for (var i = 0; i < 3; i += 1) {
      await store.write(
        AppLogRecord(
          id: 'log_$i',
          level: AppLogLevel.info,
          message: 'message $i',
          timestamp: DateTime.utc(2026, 6, 23, i),
        ),
      );
    }

    final records = await store.readAll();

    expect(records.map((record) => record.id), ['log_2', 'log_1']);
    expect(File('${directory.path}/log_0.json').existsSync(), isFalse);
  });

  test('AppLog sanitizes non JSON extra values before writing', () async {
    final directory = await Directory.systemTemp.createTemp(
      'app_log_kit_sanitize_test_',
    );
    addTearDown(() => directory.delete(recursive: true));

    final store = AppLogStore(directory: directory);
    await AppLog.init(
      store: store,
      collectAndroidNativeCrashes: false,
      collectAndroidProcessExits: false,
    );

    await AppLog.info(
      'extra test',
      extra: {
        'time': DateTime.utc(2026, 6, 23),
        'nested': {'uri': Uri.parse('https://example.com')},
      },
    );

    final records = await store.readAll();

    expect(records, hasLength(1));
    expect(records.single.extra?['time'], '2026-06-23 00:00:00.000Z');
    expect(records.single.extra?['nested'], {'uri': 'https://example.com'});
  });

  test('native Android bridge sends collector flags', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AppLogNativeBridge.channel, (call) async {
          calls.add(call);
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(AppLogNativeBridge.channel, null);
    });

    await AppLogNativeBridge.installAndroidCollectors(
      collectNativeCrashes: true,
      collectProcessExits: true,
    );

    expect(calls, hasLength(1));
    expect(calls.single.method, 'installAndroidCollectors');
    expect(calls.single.arguments, {
      'collectNativeCrashes': true,
      'collectProcessExits': true,
    });
  });

  test('native iOS bridge sends collector flags', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AppLogNativeBridge.channel, (call) async {
          calls.add(call);
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(AppLogNativeBridge.channel, null);
    });

    await AppLogNativeBridge.installIosCollectors(
      collectUncaughtExceptions: true,
      collectMetricKitDiagnostics: true,
    );

    expect(calls, hasLength(1));
    expect(calls.single.method, 'installIosCollectors');
    expect(calls.single.arguments, {
      'collectUncaughtExceptions': true,
      'collectMetricKitDiagnostics': true,
    });
  });

  test('package declares the iOS plugin collector files', () async {
    final pubspec = await File('pubspec.yaml').readAsString();
    expect(pubspec, contains('ios:'));
    expect(pubspec, contains('pluginClass: AppLogKitPlugin'));

    final plugin = File('ios/Classes/AppLogKitPlugin.swift');
    final collector = File('ios/Classes/AppLogIosCollector.swift');

    expect(plugin.existsSync(), isTrue);
    expect(collector.existsSync(), isTrue);

    final collectorSource = await collector.readAsString();
    expect(collectorSource, contains('NSSetUncaughtExceptionHandler'));
    expect(collectorSource, contains('MXMetricManager'));
    expect(collectorSource, contains('MXDiagnosticPayload'));
  });

  testWidgets('AppLogScope shows a floating log entry', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AppLogScope(child: SizedBox.expand())),
    );

    expect(find.byType(AppLogFloatingButton), findsOneWidget);
    expect(find.byIcon(Icons.article_outlined), findsOneWidget);
  });

  testWidgets('AppLogDetailPage shows readable sections and decoded stack', (
    tester,
  ) async {
    final record = AppLogRecord(
      id: 'android_crash_1',
      level: AppLogLevel.fatal,
      message: 'java.lang.OutOfMemoryError',
      timestamp: DateTime.utc(2026, 6, 24, 1, 51, 43),
      tag: 'android_crash',
      error: 'Simple simulated Android OOM',
      stackTrace:
          'java.lang.OutOfMemoryError: Simple simulated Android OOM\n'
          '\tat com.example.simple.MainActivity.configureFlutterEngine(MainActivity.kt:23)',
      extra: {'type': 'android_uncaught_exception', 'thread': 'main'},
    );

    await tester.pumpWidget(
      MaterialApp(home: AppLogDetailPage(record: record)),
    );

    expect(find.text('Summary'), findsOneWidget);
    expect(find.text('Stack Trace'), findsOneWidget);
    expect(find.text('Raw JSON'), findsOneWidget);
    expect(find.byIcon(Icons.copy), findsOneWidget);
    expect(find.text('java.lang.OutOfMemoryError'), findsOneWidget);
    expect(find.text('Simple simulated Android OOM'), findsOneWidget);
    expect(find.textContaining('\\n'), findsNothing);
    expect(
      find.textContaining('\tat com.example.simple.MainActivity'),
      findsOneWidget,
    );
  });

  testWidgets('Log pages keep the global floating button available', (
    tester,
  ) async {
    final directory = await Directory.systemTemp.createTemp(
      'app_log_kit_overlay_test_',
    );
    addTearDown(() => directory.delete(recursive: true));

    final store = AppLogStore(directory: directory);
    await store.write(
      AppLogRecord(
        id: 'log',
        level: AppLogLevel.info,
        message: 'message',
        timestamp: DateTime.utc(2026, 6, 24),
      ),
    );
    await AppLog.init(
      store: store,
      collectAndroidNativeCrashes: false,
      collectAndroidProcessExits: false,
    );

    await tester.pumpWidget(
      const MaterialApp(home: AppLogScope(child: SizedBox.expand())),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.article_outlined));
    await tester.pump();

    expect(find.byType(AppLogListPage), findsOneWidget);
    expect(find.byType(AppLogFloatingButton), findsOneWidget);

    await tester.tap(find.text('message'));
    await tester.pump();

    expect(find.byType(AppLogDetailPage), findsOneWidget);
    expect(find.byType(AppLogFloatingButton), findsOneWidget);
  });
}

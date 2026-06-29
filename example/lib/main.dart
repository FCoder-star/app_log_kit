import 'package:app_log_kit/app_log_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SimpleApp());
}

class SimpleApp extends StatelessWidget {
  const SimpleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'app_log_kit simple',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      builder: AppLogKit.builder(),
      home: const SimpleHomePage(),
    );
  }
}

class SimpleHomePage extends StatefulWidget {
  const SimpleHomePage({super.key});

  @override
  State<SimpleHomePage> createState() => _SimpleHomePageState();
}

class _SimpleHomePageState extends State<SimpleHomePage> {
  static const MethodChannel _channel = MethodChannel('app_log_kit_simple');

  String _status = 'Ready';

  Future<void> _writeInfoLog() async {
    await AppLog.info(
      'Simple info log',
      tag: 'simple',
      extra: {'source': 'button', 'time': DateTime.now()},
    );
    setState(() {
      _status = 'Info log written';
    });
  }

  Future<void> _writeErrorLog() async {
    try {
      throw StateError('Simple Dart error');
    } catch (error, stackTrace) {
      await AppLog.error(
        'Caught Dart error',
        tag: 'simple',
        error: error,
        stackTrace: stackTrace,
      );
    }
    setState(() {
      _status = 'Dart error log written';
    });
  }

  void _throwFlutterError() {
    Future<void>.microtask(() {
      throw FlutterError('Simple uncaught Flutter error');
    });
  }

  Future<void> _throwAndroidIndexError() async {
    await _channel.invokeMethod<void>('throwIndexOutOfBounds');
  }

  Future<void> _throwAndroidNullPointer() async {
    await _channel.invokeMethod<void>('throwNullPointer');
  }

  Future<void> _throwAndroidOom() async {
    await _channel.invokeMethod<void>('throwOutOfMemory');
  }

  Future<void> _clearLogs() async {
    await AppLog.clear();
    setState(() {
      _status = 'Logs cleared';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('app_log_kit simple')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(_status, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          const Text(
            'Tap the floating black log button to open the local JSON log list.',
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _writeInfoLog,
            icon: const Icon(Icons.info_outline),
            label: const Text('Write info log'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _writeErrorLog,
            icon: const Icon(Icons.error_outline),
            label: const Text('Write caught Dart error'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _throwFlutterError,
            icon: const Icon(Icons.flash_on_outlined),
            label: const Text('Throw uncaught Dart error'),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _throwAndroidIndexError,
            icon: const Icon(Icons.format_list_numbered),
            label: const Text('Crash Android: index out of bounds'),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _throwAndroidNullPointer,
            icon: const Icon(Icons.report_gmailerrorred),
            label: const Text('Crash Android: null pointer'),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _throwAndroidOom,
            icon: const Icon(Icons.memory),
            label: const Text('Crash Android: OutOfMemoryError'),
          ),
          const SizedBox(height: 24),
          TextButton.icon(
            onPressed: _clearLogs,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Clear logs'),
          ),
        ],
      ),
    );
  }
}

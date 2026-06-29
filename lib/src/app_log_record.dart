import 'dart:convert';

enum AppLogLevel { debug, info, warning, error, fatal }

class AppLogRecord {
  const AppLogRecord({
    required this.id,
    required this.level,
    required this.message,
    required this.timestamp,
    this.tag,
    this.error,
    this.stackTrace,
    this.extra,
    this.app,
    this.device,
  });

  final String id;
  final AppLogLevel level;
  final String message;
  final DateTime timestamp;
  final String? tag;
  final String? error;
  final String? stackTrace;
  final Map<String, dynamic>? extra;
  final Map<String, dynamic>? app;
  final Map<String, dynamic>? device;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'level': level.name,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
      if (tag != null) 'tag': tag,
      if (error != null) 'error': error,
      if (stackTrace != null) 'stackTrace': stackTrace,
      if (extra != null) 'extra': extra,
      if (app != null) 'app': app,
      if (device != null) 'device': device,
    };
  }

  factory AppLogRecord.fromJson(Map<String, dynamic> json) {
    return AppLogRecord(
      id: json['id'] as String? ?? '',
      level: AppLogLevel.values.firstWhere(
        (level) => level.name == json['level'],
        orElse: () => AppLogLevel.info,
      ),
      message: json['message'] as String? ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      tag: json['tag'] as String?,
      error: json['error'] as String?,
      stackTrace: json['stackTrace'] as String?,
      extra: _mapOrNull(json['extra']),
      app: _mapOrNull(json['app']),
      device: _mapOrNull(json['device']),
    );
  }

  String encode() {
    return const JsonEncoder.withIndent('  ').convert(toJson());
  }

  static Map<String, dynamic>? _mapOrNull(Object? value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return null;
  }
}

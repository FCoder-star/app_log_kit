import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'app_log_record.dart';

class AppLogStore {
  AppLogStore({Directory? directory, int maxFiles = 200})
    : _directory = directory,
      _maxFiles = maxFiles;

  Directory? _directory;
  final int _maxFiles;

  Future<Directory> get directory async {
    final existing = _directory;
    if (existing != null) {
      if (!await existing.exists()) {
        await existing.create(recursive: true);
      }
      return existing;
    }

    final root = await getApplicationDocumentsDirectory();
    final resolved = Directory('${root.path}/app_logs');
    if (!await resolved.exists()) {
      await resolved.create(recursive: true);
    }
    _directory = resolved;
    return resolved;
  }

  Future<void> write(AppLogRecord record) async {
    final dir = await directory;
    final file = File('${dir.path}/${record.id}.json');
    await file.writeAsString(record.encode(), flush: true);
    await _enforceRetention(dir);
  }

  Future<List<AppLogRecord>> readAll() async {
    final dir = await directory;
    if (!await dir.exists()) return <AppLogRecord>[];

    final files = await dir
        .list()
        .where((entity) => entity is File && entity.path.endsWith('.json'))
        .cast<File>()
        .toList();

    final records = <AppLogRecord>[];
    for (final file in files) {
      try {
        final content = await file.readAsString();
        final json = jsonDecode(content) as Map<String, dynamic>;
        records.add(AppLogRecord.fromJson(json));
      } catch (_) {
        // Ignore malformed files so one corrupt log does not break the viewer.
      }
    }

    records.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return records;
  }

  Future<void> clear() async {
    final dir = await directory;
    if (!await dir.exists()) return;

    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.json')) {
        await entity.delete();
      }
    }
  }

  Future<void> _enforceRetention(Directory dir) async {
    if (_maxFiles <= 0) return;

    final files = await dir
        .list()
        .where((entity) => entity is File && entity.path.endsWith('.json'))
        .cast<File>()
        .toList();

    if (files.length <= _maxFiles) return;

    files.sort((a, b) {
      return b.statSync().modified.compareTo(a.statSync().modified);
    });

    for (final file in files.skip(_maxFiles)) {
      try {
        await file.delete();
      } catch (_) {
        // Retention cleanup should not break log writes.
      }
    }
  }
}

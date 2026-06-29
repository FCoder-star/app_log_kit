import 'package:flutter/material.dart';

import 'app_log.dart';
import 'app_log_detail_page.dart';
import 'app_log_record.dart';

class AppLogListPage extends StatefulWidget {
  const AppLogListPage({super.key, this.onBack, this.onRecordSelected});

  final VoidCallback? onBack;
  final ValueChanged<AppLogRecord>? onRecordSelected;

  @override
  State<AppLogListPage> createState() => _AppLogListPageState();
}

class _AppLogListPageState extends State<AppLogListPage> {
  late Future<List<AppLogRecord>> _future;

  @override
  void initState() {
    super.initState();
    _future = AppLog.readAll();
  }

  void _reload() {
    setState(() {
      _future = AppLog.readAll();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack == null
            ? null
            : IconButton(
                tooltip: '返回',
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back),
              ),
        title: const Text('本地日志'),
        actions: <Widget>[
          IconButton(
            tooltip: '刷新',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: '清空',
            onPressed: () async {
              await AppLog.clear();
              if (mounted) _reload();
            },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: FutureBuilder<List<AppLogRecord>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          final records = snapshot.data ?? const <AppLogRecord>[];
          if (records.isEmpty) {
            return const Center(child: Text('暂无日志'));
          }

          return ListView.separated(
            itemCount: records.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final record = records[index];
              return ListTile(
                leading: _LevelDot(level: record.level),
                title: Text(
                  record.message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  <String>[
                    record.level.name.toUpperCase(),
                    if (record.tag != null) record.tag!,
                    record.timestamp.toIso8601String(),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  final onRecordSelected = widget.onRecordSelected;
                  if (onRecordSelected != null) {
                    onRecordSelected(record);
                    return;
                  }
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AppLogDetailPage(record: record),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _LevelDot extends StatelessWidget {
  const _LevelDot({required this.level});

  final AppLogLevel level;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: switch (level) {
          AppLogLevel.debug => Colors.blueGrey,
          AppLogLevel.info => Colors.blue,
          AppLogLevel.warning => Colors.orange,
          AppLogLevel.error => Colors.red,
          AppLogLevel.fatal => Colors.purple,
        },
        shape: BoxShape.circle,
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_log_record.dart';

class AppLogDetailPage extends StatelessWidget {
  const AppLogDetailPage({super.key, required this.record, this.onBack});

  final AppLogRecord record;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: onBack == null
            ? null
            : IconButton(
                tooltip: '返回',
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back),
              ),
        title: const Text('日志详情'),
        actions: [
          IconButton(
            tooltip: '复制',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: record.encode()));
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('日志已复制')));
              }
            },
            icon: const Icon(Icons.copy),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Section(
              title: 'Summary',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Field(
                    label: 'Level',
                    value: record.level.name.toUpperCase(),
                  ),
                  _Field(label: 'Message', value: record.message),
                  _Field(
                    label: 'Time',
                    value: record.timestamp.toIso8601String(),
                  ),
                  if (record.tag != null)
                    _Field(label: 'Tag', value: record.tag!),
                  _Field(label: 'ID', value: record.id),
                ],
              ),
            ),
            if (record.error != null && record.error!.isNotEmpty)
              _Section(title: 'Error', child: SelectableText(record.error!)),
            if (record.extra != null && record.extra!.isNotEmpty)
              _Section(
                title: 'Extra',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: record.extra!.entries
                      .map(
                        (entry) => _Field(
                          label: entry.key,
                          value: _formatValue(entry.value),
                        ),
                      )
                      .toList(),
                ),
              ),
            if (record.stackTrace != null && record.stackTrace!.isNotEmpty)
              _Section(
                title: 'Stack Trace',
                child: SelectableText(
                  record.stackTrace!,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Raw JSON'),
              childrenPadding: const EdgeInsets.only(top: 8, bottom: 16),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SelectableText(
                    record.encode(),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _formatValue(Object? value) {
    if (value == null) return 'null';
    if (value is Iterable) return value.join(', ');
    return value.toString();
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          SelectableText(value),
        ],
      ),
    );
  }
}

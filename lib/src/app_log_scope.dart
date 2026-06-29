import 'package:flutter/material.dart';

import 'app_log.dart';
import 'app_log_detail_page.dart';
import 'app_log_floating_button.dart';
import 'app_log_list_page.dart';
import 'app_log_record.dart';

class AppLogScope extends StatefulWidget {
  const AppLogScope({
    super.key,
    required this.child,
    this.enabled = true,
    this.collectAndroidNativeCrashes = true,
    this.collectAndroidProcessExits = true,
    this.collectIosUncaughtExceptions = true,
    this.collectIosMetricKitDiagnostics = true,
  });

  final Widget child;
  final bool enabled;
  final bool collectAndroidNativeCrashes;
  final bool collectAndroidProcessExits;
  final bool collectIosUncaughtExceptions;
  final bool collectIosMetricKitDiagnostics;

  @override
  State<AppLogScope> createState() => _AppLogScopeState();
}

class _AppLogScopeState extends State<AppLogScope> {
  _LogOverlayPage _page = _LogOverlayPage.none;
  AppLogRecord? _selectedRecord;
  bool _initStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _initOnce();
  }

  @override
  void didUpdateWidget(covariant AppLogScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled ||
        oldWidget.collectAndroidNativeCrashes !=
            widget.collectAndroidNativeCrashes ||
        oldWidget.collectAndroidProcessExits !=
            widget.collectAndroidProcessExits ||
        oldWidget.collectIosUncaughtExceptions !=
            widget.collectIosUncaughtExceptions ||
        oldWidget.collectIosMetricKitDiagnostics !=
            widget.collectIosMetricKitDiagnostics) {
      _initStarted = false;
      _initOnce();
    }
  }

  void _initOnce() {
    if (_initStarted || !widget.enabled) return;
    if (AppLog.initialized) return;
    _initStarted = true;
    AppLog.init(
      enabled: widget.enabled,
      collectAndroidNativeCrashes: widget.collectAndroidNativeCrashes,
      collectAndroidProcessExits: widget.collectAndroidProcessExits,
      collectIosUncaughtExceptions: widget.collectIosUncaughtExceptions,
      collectIosMetricKitDiagnostics: widget.collectIosMetricKitDiagnostics,
    );
  }

  void _openList() {
    setState(() {
      _selectedRecord = null;
      _page = _LogOverlayPage.list;
    });
  }

  void _openDetail(AppLogRecord record) {
    setState(() {
      _selectedRecord = record;
      _page = _LogOverlayPage.detail;
    });
  }

  void _handleBack() {
    setState(() {
      if (_page == _LogOverlayPage.detail) {
        _selectedRecord = null;
        _page = _LogOverlayPage.list;
      } else {
        _selectedRecord = null;
        _page = _LogOverlayPage.none;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    return Stack(
      children: [
        widget.child,
        if (_page != _LogOverlayPage.none)
          Positioned.fill(child: _buildLogNavigator()),
        AppLogFloatingButton(onTap: _openList),
      ],
    );
  }

  Widget _buildLogNavigator() {
    return HeroControllerScope.none(
      child: Navigator(
        pages: [
          MaterialPage<void>(
            child: AppLogListPage(
              onBack: _handleBack,
              onRecordSelected: _openDetail,
            ),
          ),
          if (_page == _LogOverlayPage.detail && _selectedRecord != null)
            MaterialPage<void>(
              child: AppLogDetailPage(
                record: _selectedRecord!,
                onBack: _handleBack,
              ),
            ),
        ],
        onDidRemovePage: (_) {
          if (_page != _LogOverlayPage.none) {
            _handleBack();
          }
        },
      ),
    );
  }
}

enum _LogOverlayPage { none, list, detail }

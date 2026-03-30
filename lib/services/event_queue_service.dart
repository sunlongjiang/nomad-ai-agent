import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/trigger_event.dart';
import 'supabase_service.dart';

/// 本地事件队列 + 网络恢复重试
class EventQueueService extends ChangeNotifier {
  static const String _queueKey = 'pending_trigger_events';
  static const Duration _retryInterval = Duration(seconds: 30);

  final SupabaseService _supabase;
  late final SharedPreferences _prefs;
  Timer? _retryTimer;
  StreamSubscription? _connectivitySubscription;
  bool _initialized = false;

  int _pendingCount = 0;
  int get pendingCount => _pendingCount;

  EventQueueService(this._supabase);

  Future<void> initialize() async {
    if (_initialized) return;
    _prefs = await SharedPreferences.getInstance();
    _pendingCount = _getPendingEvents().length;

    // 监听网络变化，恢复时立即重试
    _connectivitySubscription =
        Connectivity().onConnectivityChanged.listen((results) {
      final hasNetwork =
          results.any((r) => r != ConnectivityResult.none);
      if (hasNetwork && _pendingCount > 0) {
        _flushQueue();
      }
    });

    // 定期重试
    _retryTimer = Timer.periodic(_retryInterval, (_) {
      if (_pendingCount > 0) _flushQueue();
    });

    // 启动时尝试清空队列
    if (_pendingCount > 0) _flushQueue();
    _initialized = true;
  }

  /// 记录触发事件（先存本地，再异步上传）
  Future<void> recordEvent(TriggerEvent event) async {
    // 存入本地队列
    final events = _getPendingEvents();
    events.add(event.toJson());
    await _prefs.setString(_queueKey, jsonEncode(events));
    _pendingCount = events.length;
    notifyListeners();

    // 尝试立即上传
    _flushQueue();
  }

  /// 清空队列，上传所有待处理事件
  Future<void> _flushQueue() async {
    final events = _getPendingEvents();
    if (events.isEmpty) return;

    try {
      final triggerEvents =
          events.map((e) => TriggerEvent.fromJson(e)).toList();
      await _supabase.uploadTriggerEvents(triggerEvents);

      // 上传成功，清空队列
      await _prefs.remove(_queueKey);
      _pendingCount = 0;
      notifyListeners();
    } catch (e) {
      // 上传失败，保留队列等下次重试
      debugPrint('EventQueue: upload failed, will retry. Error: $e');
    }
  }

  List<Map<String, dynamic>> _getPendingEvents() {
    final stored = _prefs.getString(_queueKey);
    if (stored == null) return [];
    try {
      return List<Map<String, dynamic>>.from(
          (jsonDecode(stored) as List).map((e) => Map<String, dynamic>.from(e)));
    } catch (_) {
      return [];
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _connectivitySubscription?.cancel();
    super.dispose();
  }
}

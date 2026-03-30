import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/poi.dart';

/// POI 触发状态
enum PoiTriggerState {
  upcoming, // 未到达
  confirming, // 进入范围，5秒确认中
  triggered, // 已触发
  cooldown, // 冷却期（30分钟内不重复触发）
}

/// 距离判定结果
class ProximityResult {
  final Poi poi;
  final double distanceMeters;

  const ProximityResult({required this.poi, required this.distanceMeters});
}

/// 核心距离判定服务
/// 替代围栏 SDK，完全可控的触发逻辑
class ProximityService extends ChangeNotifier {
  static const Duration confirmationWindow = Duration(seconds: 5);
  static const Duration cooldownDuration = Duration(minutes: 30);

  List<Poi> _pois = [];
  final Map<String, PoiTriggerState> _poiStates = {};
  final Map<String, DateTime> _triggerTimes = {};
  final Map<String, Timer> _confirmTimers = {};

  /// 当前最近的未触发 POI 及距离
  ProximityResult? _nearestUpcoming;
  ProximityResult? get nearestUpcoming => _nearestUpcoming;

  /// 触发回调
  void Function(Poi poi)? onPoiTriggered;

  /// 初始化 POI 列表
  void initialize(List<Poi> pois) {
    _pois = List.from(pois);
    _poiStates.clear();
    _triggerTimes.clear();
    for (final timer in _confirmTimers.values) {
      timer.cancel();
    }
    _confirmTimers.clear();

    for (final poi in _pois) {
      _poiStates[poi.id] = PoiTriggerState.upcoming;
    }
    notifyListeners();
  }

  /// 获取 POI 当前状态
  PoiTriggerState getPoiState(String poiId) {
    return _poiStates[poiId] ?? PoiTriggerState.upcoming;
  }

  /// 已触发的 POI 数量
  int get triggeredCount =>
      _poiStates.values.where((s) => s == PoiTriggerState.triggered || s == PoiTriggerState.cooldown).length;

  /// 处理位置更新（每秒调用一次）
  void onLocationUpdate(double userLat, double userLng) {
    ProximityResult? nearest;
    double nearestDistance = double.infinity;

    for (final poi in _pois) {
      final distance = _calculateDistance(userLat, userLng, poi.lat, poi.lng);
      final state = _poiStates[poi.id]!;
      final inRange = distance <= poi.geofenceRadiusM;

      switch (state) {
        case PoiTriggerState.upcoming:
          if (inRange) {
            // 进入范围，开始 5 秒确认
            _poiStates[poi.id] = PoiTriggerState.confirming;
            _startConfirmation(poi);
          }
          break;

        case PoiTriggerState.confirming:
          if (!inRange) {
            // 离开范围，取消确认（GPS 漂移过滤）
            _cancelConfirmation(poi.id);
            _poiStates[poi.id] = PoiTriggerState.upcoming;
          }
          break;

        case PoiTriggerState.triggered:
          // 已触发，不处理
          break;

        case PoiTriggerState.cooldown:
          // 检查冷却是否过期
          final triggerTime = _triggerTimes[poi.id];
          if (triggerTime != null &&
              DateTime.now().difference(triggerTime) > cooldownDuration) {
            _poiStates[poi.id] = PoiTriggerState.upcoming;
          }
          break;
      }

      // 追踪最近的未触发 POI
      if (state == PoiTriggerState.upcoming ||
          state == PoiTriggerState.confirming) {
        if (distance < nearestDistance) {
          nearestDistance = distance;
          nearest = ProximityResult(poi: poi, distanceMeters: distance);
        }
      }
    }

    final changed = _nearestUpcoming?.poi.id != nearest?.poi.id ||
        (_nearestUpcoming != null &&
            nearest != null &&
            (_nearestUpcoming!.distanceMeters - nearest.distanceMeters).abs() > 1);

    _nearestUpcoming = nearest;
    if (changed) {
      notifyListeners();
    }
  }

  /// 开始 5 秒确认窗口
  void _startConfirmation(Poi poi) {
    _confirmTimers[poi.id]?.cancel();
    _confirmTimers[poi.id] = Timer(confirmationWindow, () {
      // 5 秒后仍在范围内（状态还是 confirming），确认触发
      if (_poiStates[poi.id] == PoiTriggerState.confirming) {
        _poiStates[poi.id] = PoiTriggerState.triggered;
        _triggerTimes[poi.id] = DateTime.now();
        _confirmTimers.remove(poi.id);
        notifyListeners();
        onPoiTriggered?.call(poi);
      }
    });
  }

  /// 取消确认
  void _cancelConfirmation(String poiId) {
    _confirmTimers[poiId]?.cancel();
    _confirmTimers.remove(poiId);
  }

  /// Haversine 公式计算两点距离（米）
  static double _calculateDistance(
      double lat1, double lng1, double lat2, double lng2) {
    const earthRadius = 6371000.0; // 米
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLng / 2) *
            sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  static double _toRadians(double degrees) => degrees * pi / 180;

  @override
  void dispose() {
    for (final timer in _confirmTimers.values) {
      timer.cancel();
    }
    _confirmTimers.clear();
    super.dispose();
  }
}

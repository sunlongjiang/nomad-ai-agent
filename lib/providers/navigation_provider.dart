import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/poi.dart';
import '../models/trip_route.dart';
import '../models/trip_session.dart';
import '../models/trigger_event.dart';
import '../services/supabase_service.dart';
import '../services/location_service.dart';
import '../services/proximity_service.dart';
import '../services/tts_service.dart';
import '../services/event_queue_service.dart';

enum NavigationState {
  idle, // 未开始
  loading, // 预加载中
  navigating, // 导航中
  completed, // 路线完成
  error, // 出错
}

class NavigationProvider extends ChangeNotifier {
  final SupabaseService _supabase;
  final LocationService _location;
  final ProximityService _proximity;
  final TtsService _tts;
  final EventQueueService _eventQueue;

  NavigationState _state = NavigationState.idle;
  TripRoute? _currentRoute;
  RouteMode _currentMode = RouteMode.history;
  List<Poi> _pois = [];
  TripSession? _session;
  Poi? _activePoi; // 当前正在展示的 POI
  String? _errorMessage;
  String _deviceId = '';

  NavigationState get state => _state;
  TripRoute? get currentRoute => _currentRoute;
  RouteMode get currentMode => _currentMode;
  List<Poi> get pois => _pois;
  TripSession? get session => _session;
  Poi? get activePoi => _activePoi;
  String? get errorMessage => _errorMessage;
  ProximityService get proximity => _proximity;
  TtsService get tts => _tts;
  LocationService get location => _location;

  int get triggeredCount => _proximity.triggeredCount;
  int get totalPois => _pois.length;
  bool get isAllTriggered => triggeredCount >= totalPois;

  NavigationProvider({
    required SupabaseService supabase,
    required LocationService location,
    required ProximityService proximity,
    required TtsService tts,
    required EventQueueService eventQueue,
  })  : _supabase = supabase,
        _location = location,
        _proximity = proximity,
        _tts = tts,
        _eventQueue = eventQueue {
    _proximity.onPoiTriggered = _onPoiTriggered;
    _location.onLocationUpdate = _proximity.onLocationUpdate;
  }

  Future<void> _ensureDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    _deviceId = prefs.getString('device_id') ?? '';
    if (_deviceId.isEmpty) {
      _deviceId = const Uuid().v4();
      await prefs.setString('device_id', _deviceId);
    }
  }

  /// 设置路线模式
  void setMode(RouteMode mode) {
    _currentMode = mode;
    notifyListeners();
  }

  /// 开始游览：预加载数据 → 注册距离判定 → 开始定位
  Future<void> startNavigation(TripRoute route) async {
    _state = NavigationState.loading;
    _currentRoute = route;
    _errorMessage = null;
    notifyListeners();

    try {
      await _ensureDeviceId();

      // 1. 预加载 POI 数据
      _pois = await _supabase.fetchPoisForRoute(route.id);
      if (_pois.isEmpty) {
        _state = NavigationState.error;
        _errorMessage = '该路线暂无景点数据';
        notifyListeners();
        return;
      }

      // 2. 初始化距离判定
      _proximity.initialize(_pois);

      // 3. 创建游览会话
      _session = TripSession(
        id: const Uuid().v4(),
        routeId: route.id,
        mode: _currentMode,
        deviceId: _deviceId,
        startedAt: DateTime.now(),
      );
      try {
        await _supabase.createTripSession(_session!);
      } catch (_) {
        // 网络失败不阻塞，后续可补传
      }

      // 4. 初始化 TTS
      await _tts.initialize();

      // 5. 开始定位
      await _location.startTracking();

      _state = NavigationState.navigating;
      notifyListeners();
    } catch (e) {
      _state = NavigationState.error;
      _errorMessage = '加载失败，请检查网络后重试';
      notifyListeners();
    }
  }

  /// POI 触发回调
  void _onPoiTriggered(Poi poi) {
    _activePoi = poi;
    _session?.poisTriggeredCount = triggeredCount;
    notifyListeners();

    // 加入 TTS 队列
    final content = poi.contentForMode(_currentMode);
    _tts.enqueue(TtsQueueItem(
      text: content,
      poiId: poi.id,
      onComplete: () => _onTtsComplete(poi),
    ));

    // 记录触发事件
    _recordTriggerEvent(poi, UserAction.listened);

    // 检查是否全部完成
    if (isAllTriggered) {
      _completeNavigation();
    }
  }

  void _onTtsComplete(Poi poi) {
    // TTS 播放完成
    if (_activePoi?.id == poi.id) {
      // 当前展示的 POI 讲完了，如果没有队列就收起卡片
      if (_tts.queueLength == 0) {
        _activePoi = null;
        notifyListeners();
      }
    }
  }

  /// 用户跳过当前 POI
  void skipCurrentPoi() {
    if (_activePoi != null) {
      _recordTriggerEvent(_activePoi!, UserAction.skipped);
      _tts.skip();
      _activePoi = null;
      notifyListeners();
    }
  }

  /// 用户标记"已听完"
  void markListened() {
    if (_activePoi != null) {
      _activePoi = null;
      notifyListeners();
    }
  }

  /// 记录触发事件
  void _recordTriggerEvent(Poi poi, UserAction action) {
    final event = TriggerEvent(
      id: const Uuid().v4(),
      poiId: poi.id,
      sessionId: _session?.id ?? '',
      triggeredAt: DateTime.now(),
      mode: _currentMode,
      userAction: action,
      deviceId: _deviceId,
    );
    _eventQueue.recordEvent(event);
  }

  /// 完成导航
  Future<void> _completeNavigation() async {
    _state = NavigationState.completed;
    await _tts.stopAll();
    await _location.stopTracking();

    if (_session != null) {
      _session!.endedAt = DateTime.now();
      try {
        await _supabase.endTripSession(
          _session!.id,
          endedAt: _session!.endedAt!,
          poisTriggeredCount: _session!.poisTriggeredCount,
        );
      } catch (_) {
        // 网络失败不阻塞
      }
    }

    notifyListeners();
  }

  /// 手动结束导航
  Future<void> endNavigation() async {
    await _completeNavigation();
  }

  /// 重试加载
  Future<void> retry() async {
    if (_currentRoute != null) {
      await startNavigation(_currentRoute!);
    }
  }

  @override
  void dispose() {
    _location.stopTracking();
    _tts.stopAll();
    super.dispose();
  }
}

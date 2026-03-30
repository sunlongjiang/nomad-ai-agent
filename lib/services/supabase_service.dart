import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/poi.dart';
import '../models/trip_route.dart';
import '../models/trip_session.dart';
import '../models/trigger_event.dart';

class SupabaseService {
  late final SupabaseClient _client;

  SupabaseService._();

  static final SupabaseService instance = SupabaseService._();

  Future<void> initialize({
    required String url,
    required String anonKey,
  }) async {
    await Supabase.initialize(url: url, anonKey: anonKey);
    _client = Supabase.instance.client;
  }

  /// 获取所有路线
  Future<List<TripRoute>> fetchRoutes() async {
    final response = await _client.from('routes').select();
    return (response as List).map((r) => TripRoute.fromJson(r)).toList();
  }

  /// 获取路线的所有 POI（按顺序）
  Future<List<Poi>> fetchPoisForRoute(String routeId) async {
    // 先获取路线拿到 poi_ids 顺序
    final routeResponse =
        await _client.from('routes').select().eq('id', routeId).single();
    final route = TripRoute.fromJson(routeResponse);

    if (route.poiIds.isEmpty) return [];

    // 拉取所有 POI
    final poisResponse =
        await _client.from('pois').select().inFilter('id', route.poiIds);
    final pois = (poisResponse as List).map((p) => Poi.fromJson(p)).toList();

    // 按路线中的顺序排列
    final poiMap = {for (final poi in pois) poi.id: poi};
    return route.poiIds
        .where((id) => poiMap.containsKey(id))
        .map((id) => poiMap[id]!)
        .toList();
  }

  /// 创建游览会话
  Future<void> createTripSession(TripSession session) async {
    await _client.from('trip_sessions').insert(session.toJson());
  }

  /// 结束游览会话
  Future<void> endTripSession(String sessionId, {
    required DateTime endedAt,
    required int poisTriggeredCount,
  }) async {
    await _client.from('trip_sessions').update({
      'ended_at': endedAt.toIso8601String(),
      'pois_triggered_count': poisTriggeredCount,
    }).eq('id', sessionId);
  }

  /// 上传触发事件
  Future<void> uploadTriggerEvent(TriggerEvent event) async {
    await _client.from('trigger_events').insert(event.toJson());
  }

  /// 批量上传触发事件（离线重试用）
  Future<void> uploadTriggerEvents(List<TriggerEvent> events) async {
    if (events.isEmpty) return;
    await _client
        .from('trigger_events')
        .insert(events.map((e) => e.toJson()).toList());
  }
}

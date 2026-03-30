import 'poi.dart';

enum UserAction {
  listened,
  skipped,
  partial;
}

class TriggerEvent {
  final String id;
  final String poiId;
  final String sessionId;
  final DateTime triggeredAt;
  final RouteMode mode;
  final UserAction userAction;
  final int dwellTimeSec;
  final String deviceId;

  const TriggerEvent({
    required this.id,
    required this.poiId,
    required this.sessionId,
    required this.triggeredAt,
    required this.mode,
    required this.userAction,
    this.dwellTimeSec = 0,
    required this.deviceId,
  });

  factory TriggerEvent.fromJson(Map<String, dynamic> json) {
    return TriggerEvent(
      id: json['id'] as String,
      poiId: json['poi_id'] as String,
      sessionId: json['session_id'] as String,
      triggeredAt: DateTime.parse(json['triggered_at'] as String),
      mode: RouteMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => RouteMode.history,
      ),
      userAction: UserAction.values.firstWhere(
        (a) => a.name == json['user_action'],
        orElse: () => UserAction.partial,
      ),
      dwellTimeSec: json['dwell_time_sec'] as int? ?? 0,
      deviceId: json['device_id'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'poi_id': poiId,
      'session_id': sessionId,
      'triggered_at': triggeredAt.toIso8601String(),
      'mode': mode.name,
      'user_action': userAction.name,
      'dwell_time_sec': dwellTimeSec,
      'device_id': deviceId,
    };
  }
}

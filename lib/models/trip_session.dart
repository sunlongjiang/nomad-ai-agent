import 'poi.dart';

class TripSession {
  final String id;
  final String routeId;
  final RouteMode mode;
  final String deviceId;
  final DateTime startedAt;
  DateTime? endedAt;
  int poisTriggeredCount;

  TripSession({
    required this.id,
    required this.routeId,
    required this.mode,
    required this.deviceId,
    required this.startedAt,
    this.endedAt,
    this.poisTriggeredCount = 0,
  });

  factory TripSession.fromJson(Map<String, dynamic> json) {
    return TripSession(
      id: json['id'] as String,
      routeId: json['route_id'] as String,
      mode: RouteMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => RouteMode.history,
      ),
      deviceId: json['device_id'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      endedAt: json['ended_at'] != null
          ? DateTime.parse(json['ended_at'] as String)
          : null,
      poisTriggeredCount: json['pois_triggered_count'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'route_id': routeId,
      'mode': mode.name,
      'device_id': deviceId,
      'started_at': startedAt.toIso8601String(),
      'ended_at': endedAt?.toIso8601String(),
      'pois_triggered_count': poisTriggeredCount,
    };
  }

  bool get isActive => endedAt == null;

  Duration get elapsed => (endedAt ?? DateTime.now()).difference(startedAt);
}

class Poi {
  final String id;
  final String name;
  final double lat;
  final double lng;
  final int geofenceRadiusM;
  final String contentHistory;
  final String contentPhoto;
  final String contentRelaxed;
  final int audioDurationSec;
  final int orderInRoute;
  final bool skipSuggestion;

  const Poi({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    this.geofenceRadiusM = 50,
    required this.contentHistory,
    required this.contentPhoto,
    required this.contentRelaxed,
    this.audioDurationSec = 60,
    required this.orderInRoute,
    this.skipSuggestion = false,
  });

  factory Poi.fromJson(Map<String, dynamic> json) {
    return Poi(
      id: json['id'] as String,
      name: json['name'] as String,
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      geofenceRadiusM: json['geofence_radius_m'] as int? ?? 50,
      contentHistory: json['content_history'] as String? ?? '',
      contentPhoto: json['content_photo'] as String? ?? '',
      contentRelaxed: json['content_relaxed'] as String? ?? '',
      audioDurationSec: json['audio_duration_sec'] as int? ?? 60,
      orderInRoute: json['order_in_route'] as int,
      skipSuggestion: json['skip_suggestion'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'lat': lat,
      'lng': lng,
      'geofence_radius_m': geofenceRadiusM,
      'content_history': contentHistory,
      'content_photo': contentPhoto,
      'content_relaxed': contentRelaxed,
      'audio_duration_sec': audioDurationSec,
      'order_in_route': orderInRoute,
      'skip_suggestion': skipSuggestion,
    };
  }

  /// 根据模式获取对应内容
  String contentForMode(RouteMode mode) {
    switch (mode) {
      case RouteMode.history:
        return contentHistory;
      case RouteMode.photo:
        return contentPhoto;
      case RouteMode.relaxed:
        return contentRelaxed;
    }
  }
}

enum RouteMode {
  history,
  photo,
  relaxed;

  String get label {
    switch (this) {
      case RouteMode.history:
        return '历史深度';
      case RouteMode.photo:
        return '拍照攻略';
      case RouteMode.relaxed:
        return '休闲趣味';
    }
  }

  String get description {
    switch (this) {
      case RouteMode.history:
        return '了解每个景点背后的千年故事和历史典故';
      case RouteMode.photo:
        return '最佳拍摄角度、光线时间和构图建议';
      case RouteMode.relaxed:
        return '轻松趣味的故事和冷知识，边走边听';
    }
  }
}

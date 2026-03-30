class TripRoute {
  final String id;
  final String name;
  final int estimatedMinutes;
  final List<String> poiIds;

  const TripRoute({
    required this.id,
    required this.name,
    required this.estimatedMinutes,
    required this.poiIds,
  });

  factory TripRoute.fromJson(Map<String, dynamic> json) {
    return TripRoute(
      id: json['id'] as String,
      name: json['name'] as String,
      estimatedMinutes: json['estimated_minutes'] as int,
      poiIds: List<String>.from(json['poi_ids'] as List),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'estimated_minutes': estimatedMinutes,
      'poi_ids': poiIds,
    };
  }
}

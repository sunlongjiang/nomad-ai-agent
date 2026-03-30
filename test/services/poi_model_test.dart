import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_ai_agent/models/poi.dart';

void main() {
  group('Poi', () {
    test('fromJson 正确解析', () {
      final json = {
        'id': 'test-1',
        'name': '断桥残雪',
        'lat': 30.259,
        'lng': 120.150,
        'geofence_radius_m': 50,
        'content_history': '历史内容',
        'content_photo': '拍照内容',
        'content_relaxed': '休闲内容',
        'audio_duration_sec': 45,
        'order_in_route': 0,
        'skip_suggestion': false,
      };
      final poi = Poi.fromJson(json);

      expect(poi.id, 'test-1');
      expect(poi.name, '断桥残雪');
      expect(poi.lat, 30.259);
      expect(poi.lng, 120.150);
      expect(poi.geofenceRadiusM, 50);
      expect(poi.orderInRoute, 0);
    });

    test('fromJson 默认值', () {
      final json = {
        'id': 'test-2',
        'name': '测试',
        'lat': 30.0,
        'lng': 120.0,
        'order_in_route': 1,
      };
      final poi = Poi.fromJson(json);

      expect(poi.geofenceRadiusM, 50);
      expect(poi.audioDurationSec, 60);
      expect(poi.skipSuggestion, false);
      expect(poi.contentHistory, '');
    });

    test('contentForMode 返回正确内容', () {
      final poi = Poi(
        id: 'test',
        name: '测试',
        lat: 0,
        lng: 0,
        contentHistory: '历史',
        contentPhoto: '拍照',
        contentRelaxed: '休闲',
        orderInRoute: 0,
      );

      expect(poi.contentForMode(RouteMode.history), '历史');
      expect(poi.contentForMode(RouteMode.photo), '拍照');
      expect(poi.contentForMode(RouteMode.relaxed), '休闲');
    });

    test('toJson 和 fromJson 往返一致', () {
      final original = Poi(
        id: 'round-trip',
        name: '往返测试',
        lat: 30.259,
        lng: 120.150,
        geofenceRadiusM: 80,
        contentHistory: '历史',
        contentPhoto: '拍照',
        contentRelaxed: '休闲',
        audioDurationSec: 30,
        orderInRoute: 5,
        skipSuggestion: true,
      );
      final restored = Poi.fromJson(original.toJson());

      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.lat, original.lat);
      expect(restored.lng, original.lng);
      expect(restored.geofenceRadiusM, original.geofenceRadiusM);
      expect(restored.orderInRoute, original.orderInRoute);
      expect(restored.skipSuggestion, original.skipSuggestion);
    });
  });

  group('RouteMode', () {
    test('label 返回中文', () {
      expect(RouteMode.history.label, '历史深度');
      expect(RouteMode.photo.label, '拍照攻略');
      expect(RouteMode.relaxed.label, '休闲趣味');
    });

    test('description 不为空', () {
      for (final mode in RouteMode.values) {
        expect(mode.description.isNotEmpty, isTrue);
      }
    });
  });
}

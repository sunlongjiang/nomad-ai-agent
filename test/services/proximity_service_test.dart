import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_ai_agent/models/poi.dart';
import 'package:nomad_ai_agent/services/proximity_service.dart';

/// 创建测试用 POI
Poi _makePoi({
  required String id,
  required String name,
  required double lat,
  required double lng,
  int radius = 50,
  int order = 0,
}) {
  return Poi(
    id: id,
    name: name,
    lat: lat,
    lng: lng,
    geofenceRadiusM: radius,
    contentHistory: '$name 历史内容',
    contentPhoto: '$name 拍照内容',
    contentRelaxed: '$name 休闲内容',
    orderInRoute: order,
  );
}

void main() {
  late ProximityService service;

  // 西湖断桥坐标（近似）
  const bridgeLat = 30.2590;
  const bridgeLng = 120.1500;

  // 距断桥约 30m 的位置
  const nearLat = 30.2592;
  const nearLng = 120.1502;

  // 距断桥约 200m 的位置
  const farLat = 30.2610;
  const farLng = 120.1520;

  setUp(() {
    service = ProximityService();
  });

  tearDown(() {
    service.dispose();
  });

  group('距离计算', () {
    test('同一点距离为 0', () {
      // 利用 _calculateDistance 是 static 的特性
      // 通过 onLocationUpdate 间接验证
      final poi = _makePoi(
        id: 'p1',
        name: '断桥',
        lat: bridgeLat,
        lng: bridgeLng,
        radius: 50,
      );
      service.initialize([poi]);
      service.onLocationUpdate(bridgeLat, bridgeLng);

      // 距离为 0，应该进入确认中状态
      expect(service.getPoiState('p1'), PoiTriggerState.confirming);
    });

    test('远距离不触发', () {
      final poi = _makePoi(
        id: 'p1',
        name: '断桥',
        lat: bridgeLat,
        lng: bridgeLng,
        radius: 50,
      );
      service.initialize([poi]);
      service.onLocationUpdate(farLat, farLng);

      expect(service.getPoiState('p1'), PoiTriggerState.upcoming);
    });
  });

  group('5 秒确认窗口', () {
    test('进入范围后进入确认状态', () {
      final poi = _makePoi(
        id: 'p1',
        name: '断桥',
        lat: bridgeLat,
        lng: bridgeLng,
        radius: 50,
      );
      service.initialize([poi]);
      service.onLocationUpdate(nearLat, nearLng);

      expect(service.getPoiState('p1'), PoiTriggerState.confirming);
    });

    test('确认期间离开范围，取消确认（GPS 漂移过滤）', () {
      final poi = _makePoi(
        id: 'p1',
        name: '断桥',
        lat: bridgeLat,
        lng: bridgeLng,
        radius: 50,
      );
      service.initialize([poi]);

      // 进入范围
      service.onLocationUpdate(nearLat, nearLng);
      expect(service.getPoiState('p1'), PoiTriggerState.confirming);

      // 离开范围（GPS 漂移）
      service.onLocationUpdate(farLat, farLng);
      expect(service.getPoiState('p1'), PoiTriggerState.upcoming);
    });

    test('5 秒后仍在范围内，确认触发', () {
      fakeAsync((async) {
        final poi = _makePoi(
          id: 'p1',
          name: '断桥',
          lat: bridgeLat,
          lng: bridgeLng,
          radius: 50,
        );
        service.initialize([poi]);

        Poi? triggeredPoi;
        service.onPoiTriggered = (p) => triggeredPoi = p;

        // 进入范围
        service.onLocationUpdate(nearLat, nearLng);
        expect(service.getPoiState('p1'), PoiTriggerState.confirming);

        // 快进 5 秒确认窗口
        async.elapse(const Duration(seconds: 6));

        expect(service.getPoiState('p1'), PoiTriggerState.triggered);
        expect(triggeredPoi?.id, 'p1');
      });
    });
  });

  group('触发计数', () {
    test('初始计数为 0', () {
      final pois = [
        _makePoi(id: 'p1', name: 'A', lat: 30.0, lng: 120.0, order: 0),
        _makePoi(id: 'p2', name: 'B', lat: 30.1, lng: 120.1, order: 1),
      ];
      service.initialize(pois);
      expect(service.triggeredCount, 0);
    });

    test('触发后计数增加', () {
      fakeAsync((async) {
        final poi = _makePoi(
          id: 'p1',
          name: '断桥',
          lat: bridgeLat,
          lng: bridgeLng,
          radius: 50,
        );
        service.initialize([poi]);
        service.onPoiTriggered = (_) {};

        service.onLocationUpdate(nearLat, nearLng);
        async.elapse(const Duration(seconds: 6));

        expect(service.triggeredCount, 1);
      });
    });
  });

  group('最近未触发 POI', () {
    test('返回最近的未触发 POI', () {
      final pois = [
        _makePoi(
            id: 'p1', name: '近点', lat: 30.2595, lng: 120.1505, order: 0),
        _makePoi(id: 'p2', name: '远点', lat: 30.2700, lng: 120.1600, order: 1),
      ];
      service.initialize(pois);

      // 用户在近点附近（但不在触发范围内）
      service.onLocationUpdate(30.2598, 120.1508);

      expect(service.nearestUpcoming, isNotNull);
      expect(service.nearestUpcoming!.poi.id, 'p1');
    });
  });

  group('initialize', () {
    test('重新初始化清空状态', () {
      fakeAsync((async) {
        final poi = _makePoi(
          id: 'p1',
          name: '断桥',
          lat: bridgeLat,
          lng: bridgeLng,
          radius: 50,
        );
        service.initialize([poi]);
        service.onPoiTriggered = (_) {};

        service.onLocationUpdate(nearLat, nearLng);
        async.elapse(const Duration(seconds: 6));
        expect(service.getPoiState('p1'), PoiTriggerState.triggered);

        // 重新初始化
        service.initialize([poi]);
        expect(service.getPoiState('p1'), PoiTriggerState.upcoming);
        expect(service.triggeredCount, 0);
      });
    });
  });
}

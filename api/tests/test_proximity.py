"""proximity_service 核心逻辑测试 — 22 条路径中的 8 条"""

from datetime import datetime, timedelta
from api.services.proximity_service import (
    PoiData,
    PoiState,
    check_proximity,
    haversine,
)
from api.models.schemas import PoiTriggerState
from api.config import CONFIRM_WINDOW_SEC, TRIGGER_COOLDOWN_MIN


def _make_poi(id: str, lat: float, lng: float, radius: int = 50, order: int = 0) -> PoiData:
    return PoiData(
        {
            "id": id,
            "name": f"POI-{id}",
            "lat": lat,
            "lng": lng,
            "geofence_radius_m": radius,
            "content_history": f"{id} 历史",
            "content_photo": f"{id} 拍照",
            "content_relaxed": f"{id} 休闲",
            "audio_duration_sec": 30,
            "order_in_route": order,
        }
    )


# 断桥坐标
BRIDGE_LAT, BRIDGE_LNG = 30.25986, 120.15028
# 距断桥约 30m
NEAR_LAT, NEAR_LNG = 30.2600, 120.1504
# 距断桥约 200m
FAR_LAT, FAR_LNG = 30.2615, 120.1525


class TestHaversine:
    def test_same_point_is_zero(self):
        assert haversine(BRIDGE_LAT, BRIDGE_LNG, BRIDGE_LAT, BRIDGE_LNG) == 0.0

    def test_known_distance(self):
        dist = haversine(BRIDGE_LAT, BRIDGE_LNG, NEAR_LAT, NEAR_LNG)
        assert 10 < dist < 50  # 约 30m

    def test_far_distance(self):
        dist = haversine(BRIDGE_LAT, BRIDGE_LNG, FAR_LAT, FAR_LNG)
        assert dist > 100


class TestProximityStateMachine:
    def _setup(self, radius=50):
        poi = _make_poi("p1", BRIDGE_LAT, BRIDGE_LNG, radius=radius)
        states = {poi.id: PoiState()}
        return [poi], states

    def test_far_away_no_trigger(self):
        pois, states = self._setup()
        result = check_proximity(pois, states, FAR_LAT, FAR_LNG)
        assert not result.triggered
        assert states["p1"].state == PoiTriggerState.upcoming

    def test_enter_range_starts_confirming(self):
        pois, states = self._setup()
        check_proximity(pois, states, NEAR_LAT, NEAR_LNG)
        assert states["p1"].state == PoiTriggerState.confirming

    def test_leave_range_cancels_confirming(self):
        """GPS 漂移过滤"""
        pois, states = self._setup()
        check_proximity(pois, states, NEAR_LAT, NEAR_LNG)
        assert states["p1"].state == PoiTriggerState.confirming

        check_proximity(pois, states, FAR_LAT, FAR_LNG)
        assert states["p1"].state == PoiTriggerState.upcoming

    def test_confirm_after_5_seconds(self):
        pois, states = self._setup()
        t0 = datetime(2026, 3, 30, 12, 0, 0)
        check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t0)
        assert states["p1"].state == PoiTriggerState.confirming

        t1 = t0 + timedelta(seconds=CONFIRM_WINDOW_SEC + 1)
        result = check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t1)
        assert result.triggered
        assert result.poi.id == "p1"

    def test_cooldown_prevents_retrigger(self):
        pois, states = self._setup()
        t0 = datetime(2026, 3, 30, 12, 0, 0)
        check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t0)
        t1 = t0 + timedelta(seconds=6)
        check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t1)
        # 现在是 triggered/cooldown
        t2 = t1 + timedelta(seconds=1)
        result = check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t2)
        assert not result.triggered  # 不重复触发

    def test_cooldown_expires_after_30_min(self):
        pois, states = self._setup()
        t0 = datetime(2026, 3, 30, 12, 0, 0)
        check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t0)
        t1 = t0 + timedelta(seconds=6)
        check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t1)
        # 跳过冷却
        t2 = t1 + timedelta(seconds=1)
        check_proximity(pois, states, FAR_LAT, FAR_LNG, now=t2)  # 离开

        t3 = t2 + timedelta(minutes=TRIGGER_COOLDOWN_MIN + 1)
        check_proximity(pois, states, FAR_LAT, FAR_LNG, now=t3)
        assert states["p1"].state == PoiTriggerState.upcoming  # 恢复

    def test_multiple_pois_route_order_priority(self):
        """多 POI 同时触发时，按路线顺序优先"""
        poi_a = _make_poi("a", BRIDGE_LAT, BRIDGE_LNG, radius=100, order=1)
        poi_b = _make_poi("b", BRIDGE_LAT + 0.0001, BRIDGE_LNG, radius=100, order=0)
        pois = [poi_a, poi_b]
        states = {p.id: PoiState() for p in pois}

        t0 = datetime(2026, 3, 30, 12, 0, 0)
        check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t0)
        t1 = t0 + timedelta(seconds=6)
        result = check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t1)

        assert result.triggered
        assert result.poi.id == "b"  # order=0 优先

    def test_nearest_poi_tracking(self):
        poi_near = _make_poi("near", 30.2600, 120.1505, order=0)
        poi_far = _make_poi("far", 30.2700, 120.1600, order=1)
        pois = [poi_near, poi_far]
        states = {p.id: PoiState() for p in pois}

        result = check_proximity(pois, states, 30.2605, 120.1508)
        assert result.nearest is not None
        assert result.nearest[0].id == "near"

    def test_triggered_count(self):
        pois, states = self._setup()
        t0 = datetime(2026, 3, 30, 12, 0, 0)
        check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t0)
        t1 = t0 + timedelta(seconds=6)
        result = check_proximity(pois, states, NEAR_LAT, NEAR_LNG, now=t1)
        assert result.triggered_count == 1
        assert result.total == 1


class TestExcludePoiIds:
    def test_excluded_pois_start_in_cooldown(self):
        poi = _make_poi("p1", BRIDGE_LAT, BRIDGE_LNG)
        states = {poi.id: PoiState()}
        # 模拟 exclude
        states["p1"].state = PoiTriggerState.cooldown
        states["p1"].trigger_time = datetime.utcnow()

        result = check_proximity([poi], states, NEAR_LAT, NEAR_LNG)
        assert not result.triggered
        assert result.triggered_count == 1

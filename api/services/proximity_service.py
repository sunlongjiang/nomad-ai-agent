"""核心触发判定逻辑 — 从 Flutter proximity_service.dart 移植

状态机：
  upcoming ──(进入半径)──> confirming
  confirming ──(5s仍在)──> triggered
  confirming ──(离开)────> upcoming   (GPS漂移过滤)
  triggered ─────────────> cooldown
  cooldown ──(30min后)──> upcoming
"""

import math
from datetime import datetime, timedelta
from typing import Optional
from api.config import CONFIRM_WINDOW_SEC, TRIGGER_COOLDOWN_MIN
from api.models.schemas import PoiTriggerState, RouteMode


class PoiData:
    """从 Supabase 拉取的 POI 数据"""

    def __init__(self, row: dict):
        self.id: str = row["id"]
        self.name: str = row["name"]
        self.lat: float = row["lat"]
        self.lng: float = row["lng"]
        self.radius_m: int = row.get("geofence_radius_m", 50)
        self.content_history: str = row.get("content_history", "")
        self.content_photo: str = row.get("content_photo", "")
        self.content_relaxed: str = row.get("content_relaxed", "")
        self.audio_duration_sec: int = row.get("audio_duration_sec", 60)
        self.order: int = row.get("order_in_route", 0)

    def content_for_mode(self, mode: RouteMode) -> str:
        return {
            RouteMode.history: self.content_history,
            RouteMode.photo: self.content_photo,
            RouteMode.relaxed: self.content_relaxed,
        }[mode]


class PoiState:
    """每个 POI 的运行时触发状态"""

    def __init__(self):
        self.state: PoiTriggerState = PoiTriggerState.upcoming
        self.confirm_start: Optional[datetime] = None
        self.trigger_time: Optional[datetime] = None


class ProximityResult:
    def __init__(
        self,
        triggered: bool,
        poi: Optional[PoiData] = None,
        nearest: Optional[tuple[PoiData, float]] = None,
        triggered_count: int = 0,
        total: int = 0,
    ):
        self.triggered = triggered
        self.poi = poi
        self.nearest = nearest  # (poi, distance_m)
        self.triggered_count = triggered_count
        self.total = total


def check_proximity(
    pois: list[PoiData],
    poi_states: dict[str, PoiState],
    user_lat: float,
    user_lng: float,
    now: Optional[datetime] = None,
) -> ProximityResult:
    """
    每次位置上报调用一次。纯函数（除了修改 poi_states 引用）。
    返回是否有新触发，以及最近的未触发 POI。
    """
    now = now or datetime.utcnow()
    newly_triggered: Optional[PoiData] = None
    nearest: Optional[tuple[PoiData, float]] = None
    nearest_dist = float("inf")

    for poi in pois:
        st = poi_states[poi.id]
        dist = haversine(user_lat, user_lng, poi.lat, poi.lng)
        in_range = dist <= poi.radius_m

        if st.state == PoiTriggerState.upcoming:
            if in_range:
                st.state = PoiTriggerState.confirming
                st.confirm_start = now

        elif st.state == PoiTriggerState.confirming:
            if not in_range:
                # GPS 漂移，取消确认
                st.state = PoiTriggerState.upcoming
                st.confirm_start = None
            elif (now - st.confirm_start).total_seconds() >= CONFIRM_WINDOW_SEC:
                # 5 秒确认通过
                st.state = PoiTriggerState.triggered
                st.trigger_time = now
                st.confirm_start = None
                # 多 POI 同时触发时按路线顺序取第一个
                if newly_triggered is None or poi.order < newly_triggered.order:
                    newly_triggered = poi

        elif st.state == PoiTriggerState.triggered:
            # 立即转入冷却
            st.state = PoiTriggerState.cooldown

        elif st.state == PoiTriggerState.cooldown:
            if st.trigger_time and (now - st.trigger_time) > timedelta(
                minutes=TRIGGER_COOLDOWN_MIN
            ):
                st.state = PoiTriggerState.upcoming
                st.trigger_time = None

        # 追踪最近的未触发 POI
        if st.state in (PoiTriggerState.upcoming, PoiTriggerState.confirming):
            if dist < nearest_dist:
                nearest_dist = dist
                nearest = (poi, dist)

    triggered_count = sum(
        1
        for s in poi_states.values()
        if s.state in (PoiTriggerState.triggered, PoiTriggerState.cooldown)
    )

    return ProximityResult(
        triggered=newly_triggered is not None,
        poi=newly_triggered,
        nearest=nearest,
        triggered_count=triggered_count,
        total=len(pois),
    )


def haversine(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    """两点间距离（米），Haversine 公式"""
    R = 6_371_000
    dlat = math.radians(lat2 - lat1)
    dlng = math.radians(lng2 - lng1)
    a = (
        math.sin(dlat / 2) ** 2
        + math.cos(math.radians(lat1))
        * math.cos(math.radians(lat2))
        * math.sin(dlng / 2) ** 2
    )
    return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))

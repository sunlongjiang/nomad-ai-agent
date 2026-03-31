"""会话状态管理 — 内存字典 + 超时清理"""

import asyncio
import threading
import uuid
from datetime import datetime, timedelta
from typing import Optional

from api.config import SESSION_IDLE_TIMEOUT_MIN
from api.models.schemas import RouteMode
from api.services.proximity_service import PoiData, PoiState


class SessionState:
    def __init__(
        self,
        session_id: str,
        route_id: str,
        route_name: str,
        mode: RouteMode,
        device_id: str,
        pois: list[PoiData],
        estimated_minutes: int,
        exclude_poi_ids: Optional[list[str]] = None,
    ):
        self.session_id = session_id
        self.route_id = route_id
        self.route_name = route_name
        self.mode = mode
        self.device_id = device_id
        self.pois = pois
        self.estimated_minutes = estimated_minutes
        self.created_at = datetime.utcnow()
        self.last_location_at = self.created_at
        self.ended = False

        # 初始化每个 POI 的触发状态
        self.poi_states: dict[str, PoiState] = {}
        for poi in pois:
            ps = PoiState()
            # 恢复进度：跳过已触发的 POI
            if exclude_poi_ids and poi.id in exclude_poi_ids:
                from api.models.schemas import PoiTriggerState

                ps.state = PoiTriggerState.cooldown
                ps.trigger_time = self.created_at
            self.poi_states[poi.id] = ps

        self.lock = threading.Lock()

    @property
    def triggered_count(self) -> int:
        from api.models.schemas import PoiTriggerState

        return sum(
            1
            for s in self.poi_states.values()
            if s.state in (PoiTriggerState.triggered, PoiTriggerState.cooldown)
        )

    @property
    def elapsed_minutes(self) -> int:
        end = datetime.utcnow() if not self.ended else self.last_location_at
        return int((end - self.created_at).total_seconds() / 60)


class SessionManager:
    def __init__(self):
        self._sessions: dict[str, SessionState] = {}
        self._cleanup_task: Optional[asyncio.Task] = None

    def start_cleanup_loop(self):
        if self._cleanup_task is None:
            self._cleanup_task = asyncio.create_task(self._cleanup_loop())

    async def _cleanup_loop(self):
        while True:
            await asyncio.sleep(60)
            self._cleanup_expired()

    def _cleanup_expired(self):
        now = datetime.utcnow()
        timeout = timedelta(minutes=SESSION_IDLE_TIMEOUT_MIN)
        expired = [
            sid
            for sid, s in self._sessions.items()
            if not s.ended and (now - s.last_location_at) > timeout
        ]
        for sid in expired:
            self._sessions[sid].ended = True

    def create(
        self,
        route_id: str,
        route_name: str,
        mode: RouteMode,
        device_id: str,
        pois: list[PoiData],
        estimated_minutes: int,
        exclude_poi_ids: Optional[list[str]] = None,
    ) -> SessionState:
        session_id = str(uuid.uuid4())
        session = SessionState(
            session_id=session_id,
            route_id=route_id,
            route_name=route_name,
            mode=mode,
            device_id=device_id,
            pois=pois,
            estimated_minutes=estimated_minutes,
            exclude_poi_ids=exclude_poi_ids,
        )
        self._sessions[session_id] = session
        return session

    def get(self, session_id: str) -> Optional[SessionState]:
        s = self._sessions.get(session_id)
        if s and s.ended:
            return None
        return s

    def end(self, session_id: str) -> Optional[SessionState]:
        s = self._sessions.get(session_id)
        if s:
            s.ended = True
        return s


# 全局单例
session_manager = SessionManager()

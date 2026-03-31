from enum import Enum
from typing import Optional, List
from pydantic import BaseModel, Field


class RouteMode(str, Enum):
    history = "history"
    photo = "photo"
    relaxed = "relaxed"


class UserAction(str, Enum):
    listened = "listened"
    skipped = "skipped"
    partial = "partial"


class PoiTriggerState(str, Enum):
    upcoming = "upcoming"
    confirming = "confirming"
    triggered = "triggered"
    cooldown = "cooldown"


# ── Request models ──


class CreateSessionRequest(BaseModel):
    route_id: str
    mode: RouteMode
    device_id: str
    exclude_poi_ids: Optional[List[str]] = Field(
        default=None,
        description="已触发的 POI ID 列表，用于会话恢复时跳过",
    )


class LocationRequest(BaseModel):
    lat: float = Field(ge=-90, le=90)
    lng: float = Field(ge=-180, le=180)
    accuracy: Optional[float] = Field(default=None, ge=0)


class ActionRequest(BaseModel):
    poi_id: str
    action: UserAction


# ── Response models ──


class PoiBrief(BaseModel):
    name: str
    distance_m: int
    order: int


class PoiDetail(BaseModel):
    id: str
    name: str
    content: str
    audio_duration_sec: int
    order: int


class Progress(BaseModel):
    triggered: int
    total: int


class CreateSessionResponse(BaseModel):
    session_id: str
    route_name: str
    total_pois: int
    estimated_minutes: int


class LocationResponse(BaseModel):
    triggered: bool
    poi: Optional[PoiDetail] = None
    nearest_poi: Optional[PoiBrief] = None
    progress: Progress


class EndSessionResponse(BaseModel):
    session_id: str
    duration_minutes: int
    pois_triggered: int
    pois_total: int


class RouteItem(BaseModel):
    id: str
    name: str
    estimated_minutes: int
    poi_count: int
    modes: List[str]


class ErrorResponse(BaseModel):
    error: str
    message: str

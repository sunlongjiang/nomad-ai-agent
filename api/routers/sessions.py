import uuid
from datetime import datetime
from fastapi import APIRouter, HTTPException

from api.models.schemas import (
    CreateSessionRequest,
    CreateSessionResponse,
    LocationRequest,
    LocationResponse,
    ActionRequest,
    EndSessionResponse,
    PoiDetail,
    PoiBrief,
    Progress,
    RouteItem,
)
from api.services.session_manager import session_manager
from api.services.proximity_service import PoiData, check_proximity
from api.services.supabase_client import get_supabase

router = APIRouter(prefix="/api/v1")


@router.get("/routes", response_model=list[RouteItem])
def list_routes():
    """获取可用路线列表"""
    sb = get_supabase()
    resp = sb.table("routes").select("*").execute()
    return [
        RouteItem(
            id=r["id"],
            name=r["name"],
            estimated_minutes=r["estimated_minutes"],
            poi_count=len(r.get("poi_ids", [])),
            modes=["history", "photo", "relaxed"],
        )
        for r in resp.data
    ]


@router.post("/sessions", response_model=CreateSessionResponse, status_code=201)
def create_session(req: CreateSessionRequest):
    """开始游览会话"""
    sb = get_supabase()

    # 拉取路线
    route_resp = sb.table("routes").select("*").eq("id", req.route_id).execute()
    if not route_resp.data:
        raise HTTPException(
            status_code=404,
            detail={"error": "ROUTE_NOT_FOUND", "message": "路线不存在"},
        )
    route = route_resp.data[0]

    # 拉取 POI 并按路线顺序排列
    poi_ids = route.get("poi_ids", [])
    if not poi_ids:
        raise HTTPException(
            status_code=404,
            detail={"error": "ROUTE_NOT_FOUND", "message": "路线无景点数据"},
        )

    poi_resp = sb.table("pois").select("*").in_("id", poi_ids).execute()
    poi_map = {p["id"]: p for p in poi_resp.data}
    ordered_pois = [
        PoiData(poi_map[pid]) for pid in poi_ids if pid in poi_map
    ]

    # 创建会话
    session = session_manager.create(
        route_id=req.route_id,
        route_name=route["name"],
        mode=req.mode,
        device_id=req.device_id,
        pois=ordered_pois,
        estimated_minutes=route["estimated_minutes"],
        exclude_poi_ids=req.exclude_poi_ids,
    )

    # 异步写入 Supabase（不阻塞响应）
    try:
        sb.table("trip_sessions").insert(
            {
                "id": session.session_id,
                "route_id": req.route_id,
                "mode": req.mode.value,
                "device_id": req.device_id,
                "started_at": session.created_at.isoformat(),
                "pois_triggered_count": 0,
            }
        ).execute()
    except Exception:
        pass  # 网络失败不阻塞

    return CreateSessionResponse(
        session_id=session.session_id,
        route_name=route["name"],
        total_pois=len(ordered_pois),
        estimated_minutes=route["estimated_minutes"],
    )


@router.post("/sessions/{session_id}/location", response_model=LocationResponse)
def report_location(session_id: str, req: LocationRequest):
    """上报位置，返回触发判定结果"""
    session = session_manager.get(session_id)
    if not session:
        raise HTTPException(
            status_code=404,
            detail={
                "error": "SESSION_NOT_FOUND",
                "message": "会话不存在或已过期",
            },
        )

    with session.lock:
        session.last_location_at = datetime.utcnow()
        result = check_proximity(
            session.pois, session.poi_states, req.lat, req.lng
        )

    resp = LocationResponse(
        triggered=result.triggered,
        progress=Progress(
            triggered=result.triggered_count, total=result.total
        ),
    )

    if result.triggered and result.poi:
        resp.poi = PoiDetail(
            id=result.poi.id,
            name=result.poi.name,
            content=result.poi.content_for_mode(session.mode),
            audio_duration_sec=result.poi.audio_duration_sec,
            order=result.poi.order,
        )
        # 写入触发事件（异步，不阻塞）
        try:
            sb = get_supabase()
            sb.table("trigger_events").insert(
                {
                    "id": str(uuid.uuid4()),
                    "poi_id": result.poi.id,
                    "session_id": session_id,
                    "triggered_at": datetime.utcnow().isoformat(),
                    "mode": session.mode.value,
                    "user_action": "partial",
                    "dwell_time_sec": 0,
                    "device_id": session.device_id,
                }
            ).execute()
        except Exception:
            pass

    if result.nearest:
        poi, dist = result.nearest
        resp.nearest_poi = PoiBrief(
            name=poi.name, distance_m=int(dist), order=poi.order
        )

    return resp


@router.post("/sessions/{session_id}/action")
def report_action(session_id: str, req: ActionRequest):
    """上报用户操作（可选）"""
    session = session_manager.get(session_id)
    if not session:
        raise HTTPException(
            status_code=404,
            detail={
                "error": "SESSION_NOT_FOUND",
                "message": "会话不存在或已过期",
            },
        )

    # 更新 trigger_events 中对应记录的 user_action
    try:
        sb = get_supabase()
        sb.table("trigger_events").update(
            {"user_action": req.action.value}
        ).eq("session_id", session_id).eq("poi_id", req.poi_id).execute()
    except Exception:
        pass

    return {"ok": True}


@router.post("/sessions/{session_id}/end", response_model=EndSessionResponse)
def end_session(session_id: str):
    """结束游览会话"""
    session = session_manager.end(session_id)
    if not session:
        raise HTTPException(
            status_code=404,
            detail={
                "error": "SESSION_NOT_FOUND",
                "message": "会话不存在或已过期",
            },
        )

    # 更新 Supabase
    try:
        sb = get_supabase()
        sb.table("trip_sessions").update(
            {
                "ended_at": datetime.utcnow().isoformat(),
                "pois_triggered_count": session.triggered_count,
            }
        ).eq("id", session_id).execute()
    except Exception:
        pass

    return EndSessionResponse(
        session_id=session_id,
        duration_minutes=session.elapsed_minutes,
        pois_triggered=session.triggered_count,
        pois_total=len(session.pois),
    )

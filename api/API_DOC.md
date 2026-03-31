# Nomad AI Guide API 接入文档

> 景区主动引导触发判定服务 — 第三方接入指南

**版本：** v0.1.0
**Base URL：** `http://your-server:8080/api/v1`
**协议：** HTTP REST, JSON

---

## 快速开始

3 步完成接入：

```
1. GET  /routes                          → 拿到路线 ID
2. POST /sessions                        → 用路线 ID 创建游览会话
3. POST /sessions/{id}/location (循环)   → 每 1-3 秒发一次 GPS，拿触发内容
```

完整流程约 10 行代码。

---

## 认证

所有接口需要在 Header 中传入 API Key：

```
X-API-Key: your-api-key
```

| 场景 | HTTP 状态码 | 响应 |
|------|------------|------|
| Key 缺失 | 401 | `{"error": "INVALID_API_KEY", "message": "API Key 无效或缺失"}` |
| Key 错误 | 401 | 同上 |

不需要认证的接口：`/health`、`/docs`（OpenAPI 文档页）

---

## 接口列表

| # | 方法 | 路径 | 说明 |
|---|------|------|------|
| 1 | GET | /routes | 获取可用路线列表 |
| 2 | POST | /sessions | 开始游览会话 |
| 3 | POST | /sessions/{session_id}/location | 上报位置（核心接口） |
| 4 | POST | /sessions/{session_id}/action | 上报用户操作（可选） |
| 5 | POST | /sessions/{session_id}/end | 结束游览 |

---

## 1. 获取可用路线

```
GET /api/v1/routes
```

**请求示例：**

```bash
curl -X GET http://your-server:8080/api/v1/routes \
  -H "X-API-Key: your-api-key"
```

**响应：**

```json
[
  {
    "id": "b0000001-0000-0000-0000-000000000001",
    "name": "西湖经典环线",
    "estimated_minutes": 90,
    "poi_count": 6,
    "modes": ["history", "photo", "relaxed"]
  }
]
```

**字段说明：**

| 字段 | 类型 | 说明 |
|------|------|------|
| id | string (UUID) | 路线 ID，创建会话时使用 |
| name | string | 路线名称 |
| estimated_minutes | int | 预估游览时长（分钟） |
| poi_count | int | 景点数量 |
| modes | string[] | 支持的讲解模式 |

**讲解模式说明：**

| mode | 含义 | 适合场景 |
|------|------|---------|
| `history` | 历史深度 | 对历史文化感兴趣的用户 |
| `photo` | 拍照攻略 | 想拍好照片的用户（推荐角度、光线、构图） |
| `relaxed` | 休闲趣味 | 轻松游览的用户（冷知识、趣闻） |

---

## 2. 开始游览会话

```
POST /api/v1/sessions
```

**请求体：**

```json
{
  "route_id": "b0000001-0000-0000-0000-000000000001",
  "mode": "history",
  "device_id": "your-user-unique-id",
  "exclude_poi_ids": []
}
```

| 参数 | 类型 | 必填 | 说明 |
|------|------|------|------|
| route_id | string | 是 | 从 GET /routes 获取的路线 ID |
| mode | string | 是 | `history` / `photo` / `relaxed` |
| device_id | string | 是 | 你方的用户唯一标识（用于数据分析，无需真实身份） |
| exclude_poi_ids | string[] | 否 | 已触发的 POI ID 列表，用于**会话恢复**（见下文） |

**请求示例：**

```bash
curl -X POST http://your-server:8080/api/v1/sessions \
  -H "X-API-Key: your-api-key" \
  -H "Content-Type: application/json" \
  -d '{
    "route_id": "b0000001-0000-0000-0000-000000000001",
    "mode": "history",
    "device_id": "user-abc-123"
  }'
```

**响应（201 Created）：**

```json
{
  "session_id": "f526e990-f450-48c9-a350-62667fb5d5c7",
  "route_name": "西湖经典环线",
  "total_pois": 6,
  "estimated_minutes": 90
}
```

**保存 `session_id`**，后续所有接口都需要它。

**错误响应：**

| HTTP 状态码 | error | 场景 |
|------------|-------|------|
| 404 | ROUTE_NOT_FOUND | route_id 不存在 |
| 422 | INVALID_PARAMS | 缺少必填字段或 mode 值非法 |

---

## 3. 上报位置（核心接口）

```
POST /api/v1/sessions/{session_id}/location
```

**这是你最频繁调用的接口。** 建议每 1-3 秒调用一次，发送用户当前 GPS 坐标。服务端会判断用户是否走到了某个景点附近，如果是，返回该景点的讲解内容。

**请求体：**

```json
{
  "lat": 30.25986,
  "lng": 120.15028,
  "accuracy": 10.0
}
```

| 参数 | 类型 | 必填 | 说明 |
|------|------|------|------|
| lat | float | 是 | 纬度（-90 ~ 90） |
| lng | float | 是 | 经度（-180 ~ 180） |
| accuracy | float | 否 | GPS 精度（米），仅用于数据记录 |

### 响应情况一：未触发

用户还没走到景点附近，返回最近的未触发景点和距离。

```json
{
  "triggered": false,
  "poi": null,
  "nearest_poi": {
    "name": "断桥残雪",
    "distance_m": 120,
    "order": 0
  },
  "progress": {
    "triggered": 0,
    "total": 6
  }
}
```

**推荐 UI 处理：** 在界面上显示"下一站：断桥残雪 ← 120m"，让用户知道系统在工作。

### 响应情况二：触发讲解

用户走到了景点附近（持续 5 秒确认后），返回讲解内容。

```json
{
  "triggered": true,
  "poi": {
    "id": "a0000001-0000-0000-0000-000000000001",
    "name": "断桥残雪",
    "content": "断桥位于白堤东端，是西湖十景之一。相传南宋时期...",
    "audio_duration_sec": 45,
    "order": 0
  },
  "nearest_poi": {
    "name": "白堤",
    "distance_m": 405,
    "order": 1
  },
  "progress": {
    "triggered": 1,
    "total": 6
  }
}
```

**推荐 UI 处理：**
1. 弹出讲解卡片，显示 `poi.name` 和 `poi.content`
2. 用 TTS 朗读 `poi.content`（预估时长 `poi.audio_duration_sec` 秒）
3. 保存 `poi.id` 到本地，用于会话恢复和上报用户操作

**响应字段说明：**

| 字段 | 类型 | 说明 |
|------|------|------|
| triggered | bool | 是否有新的景点被触发 |
| poi | object/null | 触发时返回景点详情，未触发时为 null |
| poi.id | string | 景点 ID |
| poi.name | string | 景点名称 |
| poi.content | string | 讲解文本（根据 mode 返回对应风格） |
| poi.audio_duration_sec | int | 预估朗读时长（秒） |
| poi.order | int | 在路线中的顺序（0 开始） |
| nearest_poi | object/null | 最近的未触发景点 |
| nearest_poi.name | string | 景点名称 |
| nearest_poi.distance_m | int | 与用户的直线距离（米） |
| nearest_poi.order | int | 路线顺序 |
| progress.triggered | int | 已触发的景点数 |
| progress.total | int | 总景点数 |

**错误响应：**

| HTTP 状态码 | error | 场景 |
|------------|-------|------|
| 404 | SESSION_NOT_FOUND | session_id 不存在或已过期 |
| 422 | INVALID_PARAMS | lat/lng 超出范围 |

---

## 4. 上报用户操作（可选）

```
POST /api/v1/sessions/{session_id}/action
```

用户听完或跳过讲解后，可以调此接口上报操作。**此接口为可选**，不调也不影响功能。但上报数据有助于我们优化讲解内容质量。

**请求体：**

```json
{
  "poi_id": "a0000001-0000-0000-0000-000000000001",
  "action": "listened"
}
```

| 参数 | 类型 | 必填 | 说明 |
|------|------|------|------|
| poi_id | string | 是 | 从触发响应中的 `poi.id` 获取 |
| action | string | 是 | `listened`（听完）/ `skipped`（跳过）/ `partial`（部分） |

**响应（200）：**

```json
{
  "ok": true
}
```

---

## 5. 结束游览

```
POST /api/v1/sessions/{session_id}/end
```

用户主动结束游览，或走完全部景点后调用。

**请求示例：**

```bash
curl -X POST http://your-server:8080/api/v1/sessions/{session_id}/end \
  -H "X-API-Key: your-api-key"
```

**响应（200）：**

```json
{
  "session_id": "f526e990-f450-48c9-a350-62667fb5d5c7",
  "duration_minutes": 72,
  "pois_triggered": 5,
  "pois_total": 6
}
```

| 字段 | 类型 | 说明 |
|------|------|------|
| duration_minutes | int | 游览时长（分钟） |
| pois_triggered | int | 触发的景点数 |
| pois_total | int | 路线总景点数 |

---

## 触发机制说明

你不需要在客户端实现任何触发逻辑，只需要持续发送 GPS 坐标。服务端的判定规则如下（供理解，不需要你实现）：

```
用户进入景点半径范围
        ↓
   5 秒确认窗口（防 GPS 漂移误触发）
        ↓
   仍在范围内 → 触发讲解
   离开范围   → 取消（不触发）
        ↓
   触发后 30 分钟冷却期（同一景点不重复触发）
        ↓
   多个景点同时在范围内 → 按路线顺序优先触发
```

**上报频率建议：** 每 1-3 秒一次。频率越高，触发越灵敏（5 秒确认窗口需要至少 2 次上报）。

---

## 会话恢复

如果你收到 `404 SESSION_NOT_FOUND`（可能因为服务重启），可以通过 `exclude_poi_ids` 恢复进度：

```
你的客户端应该在本地保存已触发的 POI ID 列表。
收到 404 后，重新调 POST /sessions，传入 exclude_poi_ids。
服务端会跳过这些已触发的景点，用户无感知。
```

**恢复示例：**

```json
{
  "route_id": "b0000001-0000-0000-0000-000000000001",
  "mode": "history",
  "device_id": "user-abc-123",
  "exclude_poi_ids": [
    "a0000001-0000-0000-0000-000000000001",
    "a0000001-0000-0000-0000-000000000002"
  ]
}
```

这样创建的新会话会直接将断桥残雪和白堤标记为"已触发"，进度从第 3 个景点继续。

---

## 会话超时

- 30 分钟无位置上报，会话自动过期
- 过期后调 `/location` 会返回 `404 SESSION_NOT_FOUND`
- 使用会话恢复机制重建即可

---

## 统一错误格式

所有错误响应使用统一格式：

```json
{
  "error": "ERROR_CODE",
  "message": "人类可读的错误描述"
}
```

**错误码一览：**

| HTTP 状态码 | error | 说明 | 处理建议 |
|------------|-------|------|---------|
| 401 | INVALID_API_KEY | API Key 无效或缺失 | 检查 X-API-Key 头 |
| 404 | SESSION_NOT_FOUND | 会话不存在或已过期 | 使用 exclude_poi_ids 重建会话 |
| 404 | ROUTE_NOT_FOUND | 路线不存在 | 检查 route_id |
| 422 | — | 参数校验失败 | 检查请求体字段 |

---

## 完整接入示例（Python）

```python
import time
import requests

BASE_URL = "http://your-server:8080/api/v1"
HEADERS = {
    "X-API-Key": "your-api-key",
    "Content-Type": "application/json",
}

# 1. 获取路线
routes = requests.get(f"{BASE_URL}/routes", headers=HEADERS).json()
route_id = routes[0]["id"]
print(f"路线: {routes[0]['name']}, {routes[0]['poi_count']} 个景点")

# 2. 创建会话
session = requests.post(f"{BASE_URL}/sessions", headers=HEADERS, json={
    "route_id": route_id,
    "mode": "history",
    "device_id": "demo-user-001",
}).json()
session_id = session["session_id"]
print(f"会话已创建: {session_id}")

# 3. 本地保存已触发的 POI（用于会话恢复）
triggered_poi_ids = []

# 4. 模拟用户行走，循环上报位置
# 实际场景中从 GPS 获取坐标
positions = [
    (30.2615, 120.1525),   # 远处
    (30.2600, 120.1504),   # 接近断桥
    (30.2600, 120.1504),   # 停留确认中...
    (30.2600, 120.1504),   # 触发！
]

for lat, lng in positions:
    resp = requests.post(
        f"{BASE_URL}/sessions/{session_id}/location",
        headers=HEADERS,
        json={"lat": lat, "lng": lng},
    ).json()

    if resp["triggered"]:
        poi = resp["poi"]
        triggered_poi_ids.append(poi["id"])
        print(f"[触发] {poi['name']}")
        print(f"  讲解: {poi['content'][:50]}...")

        # 上报用户操作（可选）
        requests.post(
            f"{BASE_URL}/sessions/{session_id}/action",
            headers=HEADERS,
            json={"poi_id": poi["id"], "action": "listened"},
        )
    else:
        nearest = resp.get("nearest_poi")
        if nearest:
            print(f"  下一站: {nearest['name']} ← {nearest['distance_m']}m")

    progress = resp["progress"]
    print(f"  进度: {progress['triggered']}/{progress['total']}")
    time.sleep(2)

# 5. 结束游览
result = requests.post(
    f"{BASE_URL}/sessions/{session_id}/end",
    headers=HEADERS,
).json()
print(f"游览完成: {result['pois_triggered']}/{result['pois_total']} 景点, "
      f"{result['duration_minutes']} 分钟")
```

---

## 完整接入示例（Android / Kotlin）

```kotlin
// 1. 创建会话
val session = api.post("/sessions", json = mapOf(
    "route_id" to routeId,
    "mode" to "history",
    "device_id" to deviceId,
))
val sessionId = session.getString("session_id")

// 2. 启动定位监听，每 2 秒上报
locationManager.requestLocationUpdates(2000L) { location ->
    val resp = api.post("/sessions/$sessionId/location", json = mapOf(
        "lat" to location.latitude,
        "lng" to location.longitude,
        "accuracy" to location.accuracy,
    ))

    if (resp.getBoolean("triggered")) {
        val poi = resp.getJSONObject("poi")
        showPoiCard(poi.getString("name"), poi.getString("content"))
        tts.speak(poi.getString("content"))
        // 保存到本地用于恢复
        triggeredPoiIds.add(poi.getString("id"))
    } else {
        val nearest = resp.optJSONObject("nearest_poi")
        nearest?.let {
            updateNextPoiHint(it.getString("name"), it.getInt("distance_m"))
        }
    }

    updateProgress(
        resp.getJSONObject("progress").getInt("triggered"),
        resp.getJSONObject("progress").getInt("total"),
    )
}

// 3. 处理 404（会话过期，恢复进度）
if (response.code == 404) {
    val newSession = api.post("/sessions", json = mapOf(
        "route_id" to routeId,
        "mode" to mode,
        "device_id" to deviceId,
        "exclude_poi_ids" to triggeredPoiIds,
    ))
    sessionId = newSession.getString("session_id")
}
```

---

## 完整接入示例（iOS / Swift）

```swift
// 1. 创建会话
let session = try await api.post("/sessions", body: [
    "route_id": routeId,
    "mode": "history",
    "device_id": deviceId,
])
let sessionId = session["session_id"] as! String

// 2. 启动 CLLocationManager，每次位置更新时上报
func locationManager(_ manager: CLLocationManager,
                     didUpdateLocations locations: [CLLocation]) {
    guard let location = locations.last else { return }

    Task {
        let resp = try await api.post("/sessions/\(sessionId)/location", body: [
            "lat": location.coordinate.latitude,
            "lng": location.coordinate.longitude,
            "accuracy": location.horizontalAccuracy,
        ])

        if resp["triggered"] as? Bool == true,
           let poi = resp["poi"] as? [String: Any] {
            await showPoiCard(
                name: poi["name"] as! String,
                content: poi["content"] as! String
            )
            triggeredPoiIds.append(poi["id"] as! String)
        }
    }
}

// 3. 会话恢复同 Android 逻辑
```

---

## OpenAPI 文档

服务启动后访问以下地址查看交互式 API 文档：

- **Swagger UI：** `http://your-server:8080/docs`
- **ReDoc：** `http://your-server:8080/redoc`
- **OpenAPI JSON：** `http://your-server:8080/openapi.json`

可直接在 Swagger UI 中测试所有接口。

---

## 接入检查清单

- [ ] 获取 API Key
- [ ] 调用 `GET /routes` 确认路线数据正常
- [ ] 调用 `POST /sessions` 创建测试会话
- [ ] 调用 `POST /sessions/{id}/location` 确认触发逻辑
- [ ] 实现 404 会话恢复逻辑（`exclude_poi_ids`）
- [ ] 实现 GPS 定位 + 循环上报（建议 2 秒间隔）
- [ ] 实现讲解内容展示 UI
- [ ] （可选）实现 TTS 语音播报
- [ ] （可选）调用 `POST /sessions/{id}/action` 上报用户操作
- [ ] 调用 `POST /sessions/{id}/end` 结束游览

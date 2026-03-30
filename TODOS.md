# TODOS

## 延后项

### 1. 前后台切换稳定性处理
**What:** 处理锁屏、息屏、系统杀进程、低电量时定位和 TTS 的行为
**Why:** 用户在景区走路时可能锁屏放口袋，前台定位会暂停，触发体验中断
**Pros:** 解决后用户不需要保持屏幕常亮，体验更自然
**Cons:** 后台定位需要额外权限申请（"始终允许"），增加用户摩擦
**Context:** 改用前台定位+距离判定后，App 在前台时定位可靠。但锁屏后定位暂停是已知限制。第一版要求用户保持 App 在前台（设置页提示开启屏幕常亮）。实地测试时重点观察锁屏场景的实际影响，再决定是否需要后台定位。
**Depends on:** MVP 基本功能跑通 + 实地测试数据
**Source:** Codex outside voice #3

### 2. 内容版本控制和热修复
**What:** 预加载内容的版本管理和远程更新能力
**Why:** 预加载后发现内容错误、半径不对、路线临时关闭时，无法远程修复
**Pros:** 不需要发版就能修正内容问题，响应速度快
**Cons:** 需要加版本号字段、缓存失效逻辑、可能需要后台管理界面
**Context:** MVP 只有 20-30 测试用户，内容手动维护，出错可发版修复。扩展到更多景区/更多用户时，加内容版本号 + 缓存失效 + Supabase 远程停用开关。
**Depends on:** MVP 验证成功，决定扩展
**Source:** Codex outside voice #9

### 3. 数据模型重构：关联表替代内联数组
**What:** Route.poi_ids[] + POI.order_in_route 改为 route_pois 关联表
**Why:** 当前模型中 POI 无法复用到多条路线，顺序信息重复存储
**Pros:** POI 可跨路线复用，每条路线可独立设置半径/顺序/内容
**Cons:** 查询稍复杂，预加载需要 join
**Context:** MVP 单路线不受影响。扩展到多路线时必须重构为 route_pois(route_id, poi_id, order, geofence_radius_m, content_override)。Supabase 支持 foreign table join，改动不大。
**Depends on:** 决定支持多路线
**Source:** Codex outside voice #6

### 4. 建立正式设计系统 (DESIGN.md)
**What:** 跑 /design-consultation 建立完整设计语言：调色板、字体系统、间距规则、组件库
**Why:** MVP 最小设计规格够用，但扩展时没有设计系统会导致视觉不一致
**Pros:** 所有页面视觉统一，开发时不需要临时决策颜色/间距/字体
**Cons:** 需要时间投入，MVP 阶段可能过度设计
**Context:** 当前用最小规格（#2D6A4F 深林绿 + PingFang SC + 4px 基础间距）。MVP 两个页面够用。扩展多景区/多页面时必须建立正式设计系统，否则每加一个页面都在临时发明样式。
**Depends on:** MVP 基本跑通
**Source:** /plan-design-review Pass 5

-- ============================================
-- Nomad AI Agent - Supabase 建表语句
-- 在 Dashboard SQL Editor 中执行
-- http://sbp-2zeew2s2k8lidw2y.supabase-vpc.opentrust.net/project/default/editor
-- ============================================

-- 1. POI 景点表（只读）
create table pois (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  lat double precision not null,
  lng double precision not null,
  geofence_radius_m int not null default 50,
  content_history text not null default '',
  content_photo text not null default '',
  content_relaxed text not null default '',
  audio_duration_sec int not null default 60,
  order_in_route int not null default 0,
  skip_suggestion boolean not null default false,
  created_at timestamptz not null default now()
);

-- 2. 路线表（只读）
create table routes (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  estimated_minutes int not null,
  poi_ids uuid[] not null default '{}',
  created_at timestamptz not null default now()
);

-- 3. 游览会话表
create table trip_sessions (
  id uuid primary key,
  route_id uuid not null references routes(id),
  mode text not null check (mode in ('history', 'photo', 'relaxed')),
  device_id text not null,
  started_at timestamptz not null,
  ended_at timestamptz,
  pois_triggered_count int not null default 0,
  created_at timestamptz not null default now()
);

-- 4. 触发事件表
create table trigger_events (
  id uuid primary key,
  poi_id uuid not null references pois(id),
  session_id uuid not null references trip_sessions(id),
  triggered_at timestamptz not null,
  mode text not null check (mode in ('history', 'photo', 'relaxed')),
  user_action text not null check (user_action in ('listened', 'skipped', 'partial')),
  dwell_time_sec int not null default 0,
  device_id text not null,
  created_at timestamptz not null default now()
);

-- ============================================
-- 索引
-- ============================================
create index idx_pois_order on pois(order_in_route);
create index idx_trip_sessions_device on trip_sessions(device_id);
create index idx_trip_sessions_route on trip_sessions(route_id);
create index idx_trigger_events_session on trigger_events(session_id);
create index idx_trigger_events_device on trigger_events(device_id);

-- ============================================
-- RLS 策略
-- ============================================
alter table pois enable row level security;
alter table routes enable row level security;
alter table trip_sessions enable row level security;
alter table trigger_events enable row level security;

create policy "pois_select" on pois for select using (true);
create policy "routes_select" on routes for select using (true);
create policy "trip_sessions_insert" on trip_sessions for insert with check (true);
create policy "trip_sessions_update" on trip_sessions for update using (true);
create policy "trigger_events_insert" on trigger_events for insert with check (true);

-- ============================================
-- 种子数据：西湖经典环线
-- ============================================
insert into pois (id, name, lat, lng, geofence_radius_m, content_history, content_photo, content_relaxed, audio_duration_sec, order_in_route) values
  ('a0000001-0000-0000-0000-000000000001', '断桥残雪', 30.25986, 120.15028, 50,
   '断桥位于白堤东端，是西湖十景之一。相传南宋时期，每逢冬日大雪初霁，桥面向阳一面积雪融化，而背阴一面仍覆白雪，远远望去仿佛桥面断了一截，因此得名"断桥残雪"。这里也是《白蛇传》中许仙与白娘子相遇的地方，千百年来承载着中国最动人的爱情传说。',
   '断桥是西湖最佳拍摄点之一。建议站在桥的南侧，面向北山路方向，可以同时拍到宝石山和保俶塔的倒影。清晨和傍晚光线最柔和，雨天有雾气更有意境。',
   '你知道吗？断桥其实没有断过。名字来自雪后半桥有雪半桥无雪的景象。而且这座桥在历史上被反复重建，现在你看到的是1941年重建的版本。有趣的是，许仙和白娘子的故事最早版本里，他们其实不是在断桥相遇的。',
   45, 0),
  ('a0000001-0000-0000-0000-000000000002', '白堤', 30.25700, 120.14800, 80,
   '白堤全长1公里，东起断桥，西至平湖秋月。虽然叫"白堤"，但实际上和白居易没有直接关系。白居易任杭州刺史时修建的是连接钱塘门与武林门的堤，后来被称为"白公堤"，今已不存。现在的白堤唐代已有，原名"白沙堤"。堤上桃柳相间，一株桃花一株柳，是西湖最经典的景观之一。',
   '白堤是西湖拍长焦的绝佳位置。从断桥方向走来，右手边是外西湖，左手边是北里湖，两侧水面倒影各有不同。春天桃花盛开时，建议用中长焦拍桃柳交错的纵深感。',
   '白堤上种的桃树和柳树数量是有讲究的：一株桃花一株柳，交替排列。但如果你仔细数，会发现偶尔会有"两桃一柳"的情况，这是因为有些柳树枯死后被桃树替换了。',
   30, 1),
  ('a0000001-0000-0000-0000-000000000003', '平湖秋月', 30.25480, 120.14520, 50,
   '平湖秋月是西湖十景之一，位于白堤西端。这里是赏月的最佳地点，秋天的夜晚，湖面如镜，明月倒映其中，天上水中各一轮，令人分不清是天上还是水中。"平湖秋月"四字由康熙帝亲笔题写。此处原为龙王庙，清代改建为御书楼。',
   '这里适合拍西湖全景。面向南方，可以拍到湖心亭、三潭印月和雷峰塔在一条线上的经典构图。建议使用广角镜头，将前景的石栏杆纳入画面。',
   '康熙帝六次南巡，五次到杭州，对西湖情有独钟。他题写的"平湖秋月"碑至今保存完好。有趣的是，康熙的书法水平一般，但因为是皇帝写的，所以这块碑成了国宝。',
   40, 2),
  ('a0000001-0000-0000-0000-000000000004', '孤山', 30.25350, 120.14200, 100,
   '孤山是西湖中最大的岛屿，海拔仅38米，却汇集了西泠印社、浙江省博物馆、文澜阁等众多文化古迹。宋代诗人林逋隐居于此，"梅妻鹤子"的典故便出自这里。他爱梅成痴，种梅养鹤，以梅为妻以鹤为子，写下"疏影横斜水清浅，暗香浮动月黄昏"的千古名句。',
   '孤山的拍摄重点在西泠印社和后山的梅林。冬季梅花盛开时，用微距拍梅花特写非常出色。山顶有一个小平台，是俯拍西湖和北山路的好位置。',
   '林逋为什么选择隐居孤山？据说他年轻时也是个正常社交的人，后来可能是在官场受了挫折，才选择了"梅妻鹤子"的生活方式。不过他的隐居生活其实并不孤独，经常有文人墨客来拜访他，算是一种"社交型隐居"。',
   50, 3),
  ('a0000001-0000-0000-0000-000000000005', '苏堤春晓', 30.24500, 120.14000, 80,
   '苏堤全长2.8公里，是北宋文学家苏东坡任杭州知州时，疏浚西湖，利用淤泥葑草筑成的长堤。堤上有映波、锁澜、望山、压堤、东浦、跨虹六座桥，将西湖分为里外两湖。春天的早晨，堤上桃红柳绿，莺歌燕舞，"苏堤春晓"因此成为西湖十景之首。',
   '苏堤是拍晨景的最佳地点。建议清晨6-7点来，晨雾中的苏堤有如水墨画。六座桥各有特色，其中压堤桥视角最开阔，可以同时拍到雷峰塔和北山路。',
   '苏东坡在杭州期间不仅修了苏堤，还发明了东坡肉。他被贬到杭州时心情不好，就研究做菜来排解。他的《猪肉颂》写道："黄州好猪肉，价贱如泥土。贵者不肯吃，贫者不解煮。"这位大文豪确实是个吃货。',
   55, 4),
  ('a0000001-0000-0000-0000-000000000006', '花港观鱼', 30.23800, 120.14200, 60,
   '花港观鱼是西湖十景之一，始建于南宋。园内有一处红鱼池，池中数百条红鲤鱼悠然游弋。"花港"之名源于南宋时期花家山下有一条溪流注入西湖，因溪畔花木繁盛而得名。康熙帝题写碑额时，将"鱼"字下面的四点写成了三点，据说是因为四点为火，鱼遇火则死，改为三点为水，寓意鱼在水中自在游弋。',
   '红鱼池是拍摄重点。建议用偏振镜减少水面反光，可以拍到水下红鱼的清晰画面。池边的日式石灯笼和枫树也是很好的前景元素。',
   '康熙题写的"花港观鱼"碑上，"鱼"字确实只有三点水。但这个"皇帝写错字"的故事可能是后人编的，因为在繁体书法中，"鱼"字底部写三点本来就是一种常见写法。不过这个故事确实比真相有趣多了。',
   35, 5);

insert into routes (id, name, estimated_minutes, poi_ids) values
  ('b0000001-0000-0000-0000-000000000001', '西湖经典环线', 90,
   array[
     'a0000001-0000-0000-0000-000000000001'::uuid,
     'a0000001-0000-0000-0000-000000000002'::uuid,
     'a0000001-0000-0000-0000-000000000003'::uuid,
     'a0000001-0000-0000-0000-000000000004'::uuid,
     'a0000001-0000-0000-0000-000000000005'::uuid,
     'a0000001-0000-0000-0000-000000000006'::uuid
   ]);

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'models/trip_route.dart';
import 'providers/navigation_provider.dart';
import 'services/supabase_service.dart';
import 'services/location_service.dart';
import 'services/proximity_service.dart';
import 'services/tts_service.dart';
import 'services/event_queue_service.dart';
import 'screens/route_select_screen.dart';
import 'theme.dart';

const supabaseUrl = 'http://sbp-2zeew2s2k8lidw2y.supabase-vpc.opentrust.net';
const supabaseAnonKey =
    'eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJyb2xlIjoiYW5vbiIsInJlZiI6InNicC0yemVldzJzMms4bGlkdzJ5IiwiaXNzIjoic3VwYWJhc2UiLCJpYXQiOjE3NjU5NTc3MzgsImV4cCI6MjA4MTUzMzczOH0.GHR9gkvv0ErZK0oxDBQ2B5RWSwuTmSr6MVNOv02z6XQ';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 初始化 Supabase
  await SupabaseService.instance.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );

  runApp(const NomadAiApp());
}

class NomadAiApp extends StatelessWidget {
  const NomadAiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LocationService()),
        ChangeNotifierProvider(create: (_) => ProximityService()),
        ChangeNotifierProvider(create: (_) => TtsService()),
        ChangeNotifierProvider(
          create: (_) =>
              EventQueueService(SupabaseService.instance)..initialize(),
        ),
        ChangeNotifierProxyProvider4<LocationService, ProximityService,
            TtsService, EventQueueService, NavigationProvider>(
          create: (ctx) => NavigationProvider(
            supabase: SupabaseService.instance,
            location: ctx.read<LocationService>(),
            proximity: ctx.read<ProximityService>(),
            tts: ctx.read<TtsService>(),
            eventQueue: ctx.read<EventQueueService>(),
          ),
          update: (_, location, proximity, tts, eventQueue, prev) => prev!,
        ),
      ],
      child: MaterialApp(
        title: 'Nomad AI Guide',
        theme: AppTheme.theme,
        debugShowCheckedModeBanner: false,
        home: const _HomeScreen(),
      ),
    );
  }
}

/// 首页：加载路线列表
class _HomeScreen extends StatefulWidget {
  const _HomeScreen();

  @override
  State<_HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<_HomeScreen> {
  late Future<List<TripRoute>> _routesFuture;

  @override
  void initState() {
    super.initState();
    _routesFuture = SupabaseService.instance.fetchRoutes();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TripRoute>>(
      future: _routesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppTheme.primary),
                  SizedBox(height: 16),
                  Text(
                    '正在准备你的导游...',
                    style: TextStyle(
                      fontSize: 16,
                      color: AppTheme.onSurfaceSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.cloud_off,
                        size: 48, color: AppTheme.onSurfaceSecondary),
                    const SizedBox(height: 16),
                    const Text(
                      '无法加载路线数据\n请检查网络后重试',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: AppTheme.onSurfaceSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _routesFuture =
                              SupabaseService.instance.fetchRoutes();
                        });
                      },
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final routes = snapshot.data ?? [];
        return RouteSelectScreen(routes: routes);
      },
    );
  }
}

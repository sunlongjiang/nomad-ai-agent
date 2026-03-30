import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/poi.dart';
import '../models/trip_route.dart';
import '../providers/navigation_provider.dart';
import '../services/location_service.dart';
import '../theme.dart';
import 'navigation_screen.dart';

class RouteSelectScreen extends StatelessWidget {
  final List<TripRoute> routes;

  const RouteSelectScreen({super.key, required this.routes});

  @override
  Widget build(BuildContext context) {
    // Watch NavigationProvider for loading state updates
    context.watch<NavigationProvider>();

    return Scaffold(
      backgroundColor: AppTheme.surfaceDim,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 32),
              const Text(
                '选择你的路线',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'AI 导游会在你走到景点时自动讲解',
                style: TextStyle(
                  fontSize: 16,
                  color: AppTheme.onSurfaceSecondary,
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: ListView.builder(
                  itemCount: routes.length,
                  itemBuilder: (context, index) {
                    return _RouteCard(route: routes[index]);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  final TripRoute route;

  const _RouteCard({required this.route});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavigationProvider>();
    final selectedMode = nav.currentMode;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 路线名
          Text(
            route.name,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppTheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          // 概览
          Text(
            '${route.poiIds.length} 个景点 · 约 ${route.estimatedMinutes} 分钟',
            style: const TextStyle(
              fontSize: 15,
              color: AppTheme.onSurfaceSecondary,
            ),
          ),
          const SizedBox(height: 20),
          // 模式选择
          const Text(
            '选择讲解风格',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppTheme.onSurfaceSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: RouteMode.values.map((mode) {
              final isSelected = selectedMode == mode;
              return Expanded(
                child: GestureDetector(
                  onTap: () => nav.setMode(mode),
                  child: Container(
                    margin: EdgeInsets.only(
                      right: mode != RouteMode.relaxed ? 8 : 0,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppTheme.primary.withValues(alpha: 0.1)
                          : AppTheme.surfaceDim,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? AppTheme.primary
                            : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          mode.label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? AppTheme.primary
                                : AppTheme.onSurfaceSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          // 模式描述
          Text(
            selectedMode.description,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.onSurfaceSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          // 开始按钮
          ElevatedButton(
            onPressed: nav.state == NavigationState.loading
                ? null
                : () => _startNavigation(context, route),
            child: nav.state == NavigationState.loading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    '开始游览',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _startNavigation(BuildContext context, TripRoute route) async {
    final nav = context.read<NavigationProvider>();
    final location = nav.location;

    // 权限请求（后移到点击"开始游览"时）
    final permState = await location.requestPermission();

    if (!context.mounted) return;

    if (permState == LocationPermissionState.granted) {
      await nav.startNavigation(route);
      if (!context.mounted) return;

      if (nav.state == NavigationState.navigating) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const NavigationScreen()),
        );
      } else if (nav.state == NavigationState.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(nav.errorMessage ?? '加载失败'),
            action: SnackBarAction(
              label: '重试',
              onPressed: () => _startNavigation(context, route),
            ),
          ),
        );
      }
    } else if (permState == LocationPermissionState.deniedForever) {
      _showPermissionDialog(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('需要定位权限才能使用导游功能'),
        ),
      );
    }
  }

  void _showPermissionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('需要定位权限'),
        content: const Text(
          '为了在你走到景点时自动为你讲解，我们需要知道你的位置。\n\n'
          '请在设置中开启定位权限。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('稍后再说'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.read<NavigationProvider>().location.openSettings();
            },
            child: const Text('打开设置'),
          ),
        ],
      ),
    );
  }
}

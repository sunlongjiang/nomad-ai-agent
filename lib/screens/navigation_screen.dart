import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/navigation_provider.dart';
import '../theme.dart';
import '../widgets/poi_card.dart';
import 'completion_screen.dart';

class NavigationScreen extends StatelessWidget {
  const NavigationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavigationProvider>();

    // 导航完成后跳转完成页
    if (nav.state == NavigationState.completed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const CompletionScreen()),
        );
      });
    }

    return Scaffold(
      body: Stack(
        children: [
          // 地图区域（占位，实际使用 AMap widget）
          _MapPlaceholder(nav: nav),

          // 顶部栏
          _TopBar(nav: nav),

          // 底部三态抽屉
          _BottomSheet(nav: nav),

          // FAB: 我现在该做什么
          Positioned(
            right: 16,
            bottom: _getBottomSheetPeekHeight() + 16,
            child: FloatingActionButton.small(
              backgroundColor: AppTheme.primary,
              onPressed: () => _showHelpSheet(context, nav),
              child: const Icon(Icons.help_outline, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  double _getBottomSheetPeekHeight() => 100;

  void _showHelpSheet(BuildContext context, NavigationProvider nav) {
    final nearest = nav.proximity.nearestUpcoming;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '我现在该做什么？',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (nearest != null) ...[
              Text(
                '继续往前走，前方 ${nearest.distanceMeters.toInt()} 米处是',
                style: const TextStyle(
                  fontSize: 15,
                  color: AppTheme.onSurfaceSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                nearest.poi.name,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '到达后会自动为你讲解',
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.onSurfaceSecondary.withValues(alpha: 0.7),
                ),
              ),
            ] else
              const Text(
                '你已经走完了所有景点！',
                style: TextStyle(fontSize: 15),
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

/// 地图占位（实际集成时替换为 AMap widget）
class _MapPlaceholder extends StatelessWidget {
  final NavigationProvider nav;

  const _MapPlaceholder({required this.nav});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFE8F5E9),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.map, size: 64, color: AppTheme.primary.withValues(alpha: 0.3)),
            const SizedBox(height: 8),
            Text(
              '地图加载区域',
              style: TextStyle(
                color: AppTheme.primary.withValues(alpha: 0.5),
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            if (nav.location.hasLocation)
              Text(
                '${nav.location.latitude?.toStringAsFixed(6)}, '
                '${nav.location.longitude?.toStringAsFixed(6)}',
                style: TextStyle(
                  color: AppTheme.primary.withValues(alpha: 0.4),
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 顶部栏
class _TopBar extends StatelessWidget {
  final NavigationProvider nav;

  const _TopBar({required this.nav});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 4,
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _confirmExit(context),
                  child: const Icon(Icons.arrow_back_ios, size: 20),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    nav.currentRoute?.name ?? '',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    nav.currentMode.label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${nav.triggeredCount}/${nav.totalPois} 景点',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.onSurfaceSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmExit(BuildContext context) {
    final nav = context.read<NavigationProvider>();
    final remaining = nav.totalPois - nav.triggeredCount;

    if (remaining > 0) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('确定结束？'),
          content: Text('还有 $remaining 个景点未到达'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('继续游览'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                nav.endNavigation();
              },
              style: TextButton.styleFrom(foregroundColor: AppTheme.error),
              child: const Text('结束'),
            ),
          ],
        ),
      );
    } else {
      nav.endNavigation();
    }
  }
}

/// 底部三态抽屉
class _BottomSheet extends StatelessWidget {
  final NavigationProvider nav;

  const _BottomSheet({required this.nav});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.12, // 收起态 ~80dp
      minChildSize: 0.12,
      maxChildSize: 0.75, // 全展开态 75%
      snap: true,
      snapSizes: const [0.12, 0.4, 0.75], // 三个锚点
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 10,
                offset: Offset(0, -2),
              ),
            ],
          ),
          child: ListView(
            controller: scrollController,
            padding: EdgeInsets.zero,
            children: [
              // 拖拽条
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // 内容
              if (nav.activePoi != null)
                PoiCard(
                  poi: nav.activePoi!,
                  mode: nav.currentMode,
                  ttsState: nav.tts.state,
                  queueLength: nav.tts.queueLength,
                  onSkip: nav.skipCurrentPoi,
                  onListened: nav.markListened,
                  onPause: nav.tts.pause,
                  onResume: nav.tts.resume,
                )
              else
                _NextPoiHint(nav: nav),
            ],
          ),
        );
      },
    );
  }
}

/// 未触发时显示"下一站"提示
class _NextPoiHint extends StatelessWidget {
  final NavigationProvider nav;

  const _NextPoiHint({required this.nav});

  @override
  Widget build(BuildContext context) {
    final nearest = nav.proximity.nearestUpcoming;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: nearest != null
          ? Row(
              children: [
                const Icon(Icons.place, color: AppTheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '下一站：${nearest.poi.name}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  '← ${nearest.distanceMeters.toInt()}m',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.onSurfaceSecondary,
                  ),
                ),
              ],
            )
          : const Text(
              '所有景点已到达',
              style: TextStyle(
                fontSize: 15,
                color: AppTheme.onSurfaceSecondary,
              ),
            ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/navigation_provider.dart';
import '../theme.dart';

class CompletionScreen extends StatelessWidget {
  const CompletionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.read<NavigationProvider>();
    final session = nav.session;
    final elapsed = session?.elapsed ?? Duration.zero;
    final minutes = elapsed.inMinutes;

    return Scaffold(
      backgroundColor: AppTheme.surfaceDim,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              // 成就图标
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_outline,
                  size: 48,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 24),
              // 标题
              const Text(
                '游览完成',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              // 路线名
              Text(
                nav.currentRoute?.name ?? '',
                style: const TextStyle(
                  fontSize: 18,
                  color: AppTheme.onSurfaceSecondary,
                ),
              ),
              const SizedBox(height: 32),
              // 统计
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _StatItem(
                    value: '${nav.triggeredCount}',
                    label: '个景点',
                    icon: Icons.place,
                  ),
                  const SizedBox(width: 40),
                  _StatItem(
                    value: '$minutes',
                    label: '分钟',
                    icon: Icons.timer_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // 模式标签
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  nav.currentMode.label,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              const Spacer(),
              // 返回按钮
              ElevatedButton(
                onPressed: () {
                  // 返回路线选择页
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
                child: const Text('下次再见'),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const _StatItem({
    required this.value,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: AppTheme.primary, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: AppTheme.onSurface,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: AppTheme.onSurfaceSecondary,
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import '../models/poi.dart';
import '../services/tts_service.dart';
import '../theme.dart';

class PoiCard extends StatelessWidget {
  final Poi poi;
  final RouteMode mode;
  final TtsState ttsState;
  final int queueLength;
  final VoidCallback onSkip;
  final VoidCallback onListened;
  final VoidCallback onPause;
  final VoidCallback onResume;

  const PoiCard({
    super.key,
    required this.poi,
    required this.mode,
    required this.ttsState,
    required this.queueLength,
    required this.onSkip,
    required this.onListened,
    required this.onPause,
    required this.onResume,
  });

  @override
  Widget build(BuildContext context) {
    final content = poi.contentForMode(mode);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // POI 名称
          Text(
            poi.name,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          // TTS 控制栏
          Row(
            children: [
              // 播放/暂停按钮
              GestureDetector(
                onTap: ttsState == TtsState.playing ? onPause : onResume,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(
                    ttsState == TtsState.playing
                        ? Icons.pause
                        : Icons.play_arrow,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // 状态文字
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ttsState == TtsState.playing
                          ? '正在播放'
                          : ttsState == TtsState.paused
                              ? '已暂停'
                              : '准备中...',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.onSurfaceSecondary,
                      ),
                    ),
                    if (queueLength > 0)
                      Text(
                        '还有 $queueLength 个待播',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.primary.withValues(alpha: 0.7),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // 内容文本
          Text(
            content,
            style: const TextStyle(
              fontSize: 15,
              color: AppTheme.onSurface,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 20),
          // 操作按钮
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onSkip,
                  child: const Text('跳过'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: onListened,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check, size: 18),
                      SizedBox(width: 4),
                      Text('已听完'),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_ai_agent/services/tts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Mock flutter_tts platform channel
  const channel = MethodChannel('flutter_tts');
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
      return null;
    });
  });
  // TtsService 依赖平台 TTS 引擎，单元测试中测试队列逻辑
  // 实际播放在集成测试中验证

  group('TtsQueueItem', () {
    test('创建时保存文本和 poiId', () {
      final item = TtsQueueItem(text: '测试文本', poiId: 'p1');
      expect(item.text, '测试文本');
      expect(item.poiId, 'p1');
    });

    test('onComplete 回调可为空', () {
      final item = TtsQueueItem(text: '测试');
      expect(item.onComplete, isNull);
    });

    test('onComplete 回调被调用', () {
      var called = false;
      final item = TtsQueueItem(
        text: '测试',
        onComplete: () => called = true,
      );
      item.onComplete!();
      expect(called, isTrue);
    });
  });

  group('TtsService 初始状态', () {
    test('初始状态为 idle', () {
      final service = TtsService();
      expect(service.state, TtsState.idle);
      expect(service.queueLength, 0);
      expect(service.currentItem, isNull);
      expect(service.isPlaying, isFalse);
    });
  });
}

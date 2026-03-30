import 'dart:async';
import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// TTS 队列项
class TtsQueueItem {
  final String text;
  final String? poiId;
  final VoidCallback? onComplete;

  const TtsQueueItem({
    required this.text,
    this.poiId,
    this.onComplete,
  });
}

/// TTS 播放状态
enum TtsState {
  idle,
  playing,
  paused,
}

/// TTS 服务 - 队列模式（不打断当前播放）
class TtsService extends ChangeNotifier {
  final FlutterTts _tts = FlutterTts();
  final Queue<TtsQueueItem> _queue = Queue();

  TtsState _state = TtsState.idle;
  TtsQueueItem? _currentItem;
  bool _initialized = false;

  TtsState get state => _state;
  TtsQueueItem? get currentItem => _currentItem;
  int get queueLength => _queue.length;
  bool get isPlaying => _state == TtsState.playing;

  Future<void> initialize() async {
    if (_initialized) return;

    await _tts.setLanguage('zh-CN');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);

    _tts.setCompletionHandler(() {
      final completed = _currentItem;
      _currentItem = null;
      _state = TtsState.idle;
      completed?.onComplete?.call();
      notifyListeners();
      _playNext();
    });

    _tts.setErrorHandler((msg) {
      _currentItem = null;
      _state = TtsState.idle;
      notifyListeners();
      _playNext();
    });

    _initialized = true;
  }

  /// 加入队列（不打断当前播放）
  void enqueue(TtsQueueItem item) {
    if (_state == TtsState.idle && _currentItem == null) {
      _currentItem = item;
      _play(item);
    } else {
      _queue.add(item);
    }
    notifyListeners();
  }

  /// 播放下一个
  void _playNext() {
    if (_queue.isNotEmpty) {
      final next = _queue.removeFirst();
      _currentItem = next;
      _play(next);
      notifyListeners();
    }
  }

  Future<void> _play(TtsQueueItem item) async {
    _state = TtsState.playing;
    notifyListeners();
    await _tts.speak(item.text);
  }

  /// 暂停
  Future<void> pause() async {
    if (_state == TtsState.playing) {
      await _tts.pause();
      _state = TtsState.paused;
      notifyListeners();
    }
  }

  /// 恢复
  Future<void> resume() async {
    if (_state == TtsState.paused) {
      // flutter_tts 不支持精确恢复，重新播放当前项
      if (_currentItem != null) {
        _state = TtsState.playing;
        notifyListeners();
        await _tts.speak(_currentItem!.text);
      }
    }
  }

  /// 跳过当前，播放下一个
  Future<void> skip() async {
    await _tts.stop();
    final skipped = _currentItem;
    _currentItem = null;
    _state = TtsState.idle;
    skipped?.onComplete?.call();
    notifyListeners();
    _playNext();
  }

  /// 停止所有播放和队列
  Future<void> stopAll() async {
    await _tts.stop();
    _queue.clear();
    _currentItem = null;
    _state = TtsState.idle;
    notifyListeners();
  }

  @override
  void dispose() {
    _tts.stop();
    _queue.clear();
    super.dispose();
  }
}

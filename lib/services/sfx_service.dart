import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 轻量级低延迟交互音效服务（木牌轻叩、连击升调双音、答错木鱼、古铜钱碰撞、通关礼乐）。
///
/// 通过原生 `liuyao/sfx` 通道调用 iOS/macOS `AVAudioPlayer(.ambient)` 与 Android `SoundPool`，
/// 绝不打断后台音乐，自动遵循手机静音拨片，且在 `flutter_test` 环境下自动静默降级。
class SfxService {
  SfxService._();

  static final SfxService instance = SfxService._();

  static const String _prefsKey = 'sfx_enabled';
  static const MethodChannel _channel = MethodChannel('liuyao/sfx');

  /// 连击音阶倍率：按自然音程微幅上扬（D5 -> Eb -> E -> F# -> G -> A -> B -> D6）。
  static const List<double> _comboPitchSteps = [
    1.000,
    1.059,
    1.122,
    1.189,
    1.260,
    1.335,
    1.414,
    1.498,
  ];

  final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
  final Map<String, Uint8List> _byteCache = {};
  final Set<String> _uploadedToNative = {};
  bool _prefsLoaded = false;

  /// 读取持久化的音效开关并预热核心短音效字节。
  Future<void> initialize() async {
    await _ensurePrefsLoaded();
    if (!enabled.value) return;
    unawaited(_preloadBytes('tap'));
    unawaited(_preloadBytes('correct'));
    unawaited(_preloadBytes('wrong'));
  }

  Future<void> _ensurePrefsLoaded() async {
    if (_prefsLoaded) return;
    _prefsLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefsKey);
      if (saved != null) {
        enabled.value = saved;
      }
    } catch (_) {
      // 测试环境未初始化时保留默认开启。
    }
  }

  /// 切换或设定音效开关并持久化。
  Future<void> setEnabled(bool value) async {
    _prefsLoaded = true;
    enabled.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, value);
    } catch (_) {
      // 忽略持久化异常
    }
    if (value) {
      playTap();
    }
  }

  /// 按下选项或重要操作时的温润木牌轻叩声。
  void playTap() {
    unawaited(_play('tap', volume: 0.65));
  }

  /// 答对清脆双音；[combo] 从 1 开始递增时音高随之逐级上扬。
  void playCorrect({int combo = 1}) {
    final index = (combo - 1).clamp(0, _comboPitchSteps.length - 1);
    unawaited(_play('correct', rate: _comboPitchSteps[index], volume: 0.85));
  }

  /// 答错柔和木鱼双音。
  void playWrong() {
    unawaited(_play('wrong', volume: 0.80));
  }

  /// 铜钱落袋或结算跳字时的古铜钱碰撞清音。
  void playCoin({double rate = 1.0, double volume = 0.75}) {
    unawaited(_play('coin', rate: rate, volume: volume));
  }

  /// 完成一课或一组复习时的庆祝礼乐琶音。
  void playFanfare() {
    unawaited(_play('fanfare', volume: 0.90));
  }

  Future<Uint8List?> _preloadBytes(String id) async {
    final cached = _byteCache[id];
    if (cached != null) return cached;
    try {
      final data = await rootBundle.load('assets/audio/$id.wav');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      _byteCache[id] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Future<void> _play(
    String id, {
    double rate = 1.0,
    double volume = 1.0,
  }) async {
    await _ensurePrefsLoaded();
    if (!enabled.value) return;

    try {
      final sendBytes = !_uploadedToNative.contains(id);
      Uint8List? bytes;
      if (sendBytes) {
        bytes = await _preloadBytes(id);
        if (bytes == null) return;
      }

      final response = await _channel.invokeMethod<String>('play', {
        'id': id,
        'bytes': ?bytes,
        'rate': rate,
        'volume': volume,
      });

      if (response == 'ok') {
        _uploadedToNative.add(id);
      } else if (response == 'need_bytes') {
        _uploadedToNative.remove(id);
        final retryBytes = await _preloadBytes(id);
        if (retryBytes == null) return;
        final retry = await _channel.invokeMethod<String>('play', {
          'id': id,
          'bytes': retryBytes,
          'rate': rate,
          'volume': volume,
        });
        if (retry == 'ok') {
          _uploadedToNative.add(id);
        }
      }
    } on MissingPluginException {
      // Web 或 flutter_test 下原生通道不存在时静默跳过。
    } on PlatformException {
      // 音频设备不可用时静默跳过。
    }
  }
}

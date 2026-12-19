import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rive/rive.dart' as rive;

/// Coinny 的使用场景。
enum CoinnyMood {
  /// 关卡地图：一直 idle，出现时挥一次手，之后隔一会儿再挥，点击也会挥手。
  greet,

  /// 练完一组：反复跳起来庆祝。
  celebrate,
}

/// assets/rive/coinny.riv 里的三条时间轴（画板「iPhone 16 Pro - 1」，320×320）：
/// - idle：约 2 秒一轮的待机，循环。第一帧举着一只手。
/// - wave：约 1.5 秒的挥手，播一次。第一帧和 idle 一样，切换时不会跳。
/// - celebrate：约 1.35 秒的蹲—跳—落地，播一次。
class _Plan {
  final String? base;
  final String accent;
  final Duration every;
  final String poster;

  const _Plan({
    required this.base,
    required this.accent,
    required this.every,
    required this.poster,
  });
}

const _artboardName = 'iPhone 16 Pro - 1';

const _plans = {
  CoinnyMood.greet: _Plan(
    base: 'idle',
    accent: 'wave',
    every: Duration(seconds: 8),
    poster: 'assets/images/coinny_idle.png',
  ),
  CoinnyMood.celebrate: _Plan(
    base: null,
    accent: 'celebrate',
    every: Duration(seconds: 4),
    poster: 'assets/images/coinny.png',
  ),
};

/// 整个 App 只解码一次 .riv，地图和庆祝页共用。
class _CoinnyFile {
  static Future<rive.File?>? _loading;

  static Future<rive.File?> load() {
    return _loading ??=
        rive.File.asset(
          'assets/rive/coinny.riv',
          // 用 Flutter 自己的渲染器，不另开 GPU 纹理。
          riveFactory: rive.Factory.flutter,
        ).catchError((Object error) {
          debugPrint('Coinny 动画加载失败，改用静态图：$error');
          return null;
        });
  }
}

/// 铜钱吉祥物 Coinny。动画加载前、加载失败时或测试环境里显示同构图静态图。
class Coinny extends StatefulWidget {
  /// flutter_test 没有 rive_native 原生库；测试入口把它设为 false 后只画静态占位图。
  @visibleForTesting
  static bool animationsEnabled = true;

  /// 是否启用纯 Flutter 有限时长交互与庆祝动画（遵循系统减少动态效果，不依赖 Rive FFI）。
  static bool shouldAnimate(BuildContext context) =>
      !MediaQuery.disableAnimationsOf(context);

  /// 是否启用持续循环的氛围呼吸动画（如当前课圆环呼吸脉冲）。
  /// 测试中 `animationsEnabled = false` 时关闭，防止 `pumpAndSettle` 因无限动画超时。
  static bool ambientAnimationsEnabled(BuildContext context) =>
      animationsEnabled && !MediaQuery.disableAnimationsOf(context);

  final double size;
  final CoinnyMood mood;

  /// 是否隔一会儿自动再挥手或再跳。关闭后只在出现时和点击时播放。
  final bool autoReplay;

  /// 镜像翻转。Coinny 站在路径右侧时，让举起的手朝向路径。
  final bool flipped;

  final String semanticLabel;

  const Coinny({
    super.key,
    required this.size,
    required this.mood,
    this.autoReplay = true,
    this.flipped = false,
    this.semanticLabel = 'Coinny',
  });

  @override
  State<Coinny> createState() => _CoinnyState();
}

class _CoinnyState extends State<Coinny> {
  rive.Artboard? _artboard;
  _CoinnyPainter? _painter;
  Timer? _timer;
  Timer? _firstAccent;

  @override
  void initState() {
    super.initState();
    if (Coinny.animationsEnabled) _load();
  }

  Future<void> _load() async {
    final file = await _CoinnyFile.load();
    if (!mounted || file == null) return;
    final artboard = file.artboard(_artboardName);
    if (artboard == null) return;
    final plan = _plans[widget.mood]!;
    final reduce = MediaQuery.disableAnimationsOf(context);
    setState(() {
      _artboard = artboard;
      _painter = _CoinnyPainter(plan, still: reduce);
    });
    // 系统开了「减少动态效果」时停在第一帧，点击仍然可以播放。
    if (reduce) return;
    _firstAccent = Timer(const Duration(milliseconds: 250), _playAccent);
    if (widget.autoReplay) {
      _timer = Timer.periodic(plan.every, (_) => _playAccent());
    }
  }

  void _playAccent() => _painter?.playAccent();

  @override
  void dispose() {
    _timer?.cancel();
    _firstAccent?.cancel();
    _painter?.dispose();
    _artboard?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plans[widget.mood]!;
    final artboard = _artboard;
    final painter = _painter;
    final Widget image = artboard == null || painter == null
        ? Image.asset(plan.poster, width: widget.size, height: widget.size)
        : SizedBox.square(
            dimension: widget.size,
            child: rive.RiveArtboardWidget(
              artboard: artboard,
              painter: painter,
            ),
          );
    return Semantics(
      image: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _playAccent,
        child: widget.flipped
            ? Transform.flip(flipX: true, child: image)
            : image,
      ),
    );
  }
}

/// 在一张画板上切换两条时间轴：base 循环，accent 播一次后回到 base。
/// 没有 base 时（庆祝），accent 播完停在最后一帧，不再持续占用帧循环。
base class _CoinnyPainter extends rive.BasicArtboardPainter {
  final _Plan plan;
  final bool still;
  rive.Animation? _base;
  rive.Animation? _accent;
  var _accentPlaying = false;

  _CoinnyPainter(this.plan, {required this.still})
    : super(fit: rive.Fit.contain);

  @override
  void artboardChanged(rive.Artboard artboard) {
    super.artboardChanged(artboard);
    _base?.dispose();
    _accent?.dispose();
    final base = plan.base;
    _base = base == null ? null : artboard.animationNamed(base);
    _accent = artboard.animationNamed(plan.accent);
    // 先摆好第一帧：greet 是 idle 的举手站姿，celebrate 是站立姿势。
    (_base ?? _accent)?.apply();
    notifyListeners();
  }

  void playAccent() {
    final accent = _accent;
    if (accent == null) return;
    accent.time = 0;
    _accentPlaying = true;
    scheduleRepaint();
  }

  @override
  bool advance(double elapsedSeconds) {
    final accent = _accent;
    if (_accentPlaying && accent != null) {
      final playing = accent.advanceAndApply(elapsedSeconds);
      if (!playing) {
        _accentPlaying = false;
        // 回到 idle 开头，和 wave 的最后一帧接得上。
        _base?.time = 0;
      }
      return true;
    }
    final base = _base;
    if (base == null || still) return false;
    base.advanceAndApply(elapsedSeconds);
    return true;
  }

  @override
  void dispose() {
    _base?.dispose();
    _accent?.dispose();
    _base = null;
    _accent = null;
    super.dispose();
  }
}

import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// iPhone Duo 的折痕和摄像头遮挡。坐标是 Flutter 视图里的逻辑像素。
///
/// iOS 在设备半开时给出 division 区域，完全展开后区域消失。
/// 其他平台没有这个通道，列表保持为空。
class FoldRegions {
  FoldRegions._();

  static const _channel = MethodChannel('liuyao/fold');

  static final ValueNotifier<List<FoldRegion>> regions = ValueNotifier(
    const [],
  );

  static var _started = false;

  static Future<void> start() async {
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'regions') _apply(call.arguments);
    });
    try {
      _apply(await _channel.invokeMethod<dynamic>('current'));
    } on MissingPluginException {
      // 测试和非 iOS 平台没有原生实现。
    } on PlatformException {
      // 读不到折叠区域时按普通窗口布局。
    }
  }

  static void _apply(dynamic raw) {
    if (raw is! List) {
      regions.value = const [];
      return;
    }
    final next = <FoldRegion>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final region = FoldRegion.tryParse(item);
      if (region != null) next.add(region);
    }
    regions.value = next;
  }
}

class FoldRegion {
  final String kind;
  final Rect rect;

  const FoldRegion({required this.kind, required this.rect});

  bool get isDivision => kind == 'division';
  bool get isOcclusion => kind == 'occlusion';

  /// 竖折痕把窗口分成左右两半，横折痕分成上下两半。
  bool get vertical => rect.height >= rect.width;

  static FoldRegion? tryParse(Map<dynamic, dynamic> raw) {
    final kind = raw['kind'];
    final x = raw['x'];
    final y = raw['y'];
    final w = raw['w'];
    final h = raw['h'];
    if (kind is! String || x is! num || y is! num || w is! num || h is! num) {
      return null;
    }
    if (w <= 0 || h <= 0) return null;
    return FoldRegion(
      kind: kind,
      rect: Rect.fromLTWH(
        x.toDouble(),
        y.toDouble(),
        w.toDouble(),
        h.toDouble(),
      ),
    );
  }

  DisplayFeature toDisplayFeature() {
    return DisplayFeature(
      bounds: rect,
      type: isDivision ? DisplayFeatureType.fold : DisplayFeatureType.cutout,
      // cutout 的 state 必须是 unknown，否则 debug 模式会直接断言失败。
      state: isOcclusion
          ? DisplayFeatureState.unknown
          : DisplayFeatureState.postureHalfOpened,
    );
  }
}

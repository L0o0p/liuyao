import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 图标解锁条件，预留后续扩展非打赏里程碑款式。
enum IconUnlockRule { always, tipSupporter }

class AppIconOption {
  final String id;

  /// 传给 iOS `setAlternateIconName` 的名称；`null` 表示恢复默认主图标 `AppIcon`。
  final String? iosIconName;
  final String title;
  final String subtitle;
  final String previewAsset;
  final IconUnlockRule unlockRule;

  const AppIconOption({
    required this.id,
    required this.iosIconName,
    required this.title,
    required this.subtitle,
    required this.previewAsset,
    required this.unlockRule,
  });

  bool isUnlocked({required int tipCount}) {
    return unlockRule == IconUnlockRule.always || tipCount >= 1;
  }
}

const appIconOptions = <AppIconOption>[
  AppIconOption(
    id: 'default',
    iosIconName: null,
    title: '初见爻爻',
    subtitle: '清爽茗绿',
    previewAsset: 'assets/icon.png',
    unlockRule: IconUnlockRule.always,
  ),
  AppIconOption(
    id: 'barista',
    iosIconName: 'AppIconBarista',
    title: '茶寮店员',
    subtitle: '围裙奉茶',
    previewAsset: 'assets/images/app_icons/icon_barista.png',
    unlockRule: IconUnlockRule.tipSupporter,
  ),
  AppIconOption(
    id: 'night',
    iosIconName: 'AppIconNight',
    title: '玄墨夜读',
    subtitle: '夜色鎏金',
    previewAsset: 'assets/images/app_icons/icon_night.png',
    unlockRule: IconUnlockRule.tipSupporter,
  ),
  AppIconOption(
    id: 'cinnabar',
    iosIconName: 'AppIconCinnabar',
    title: '朱砂吉印',
    subtitle: '红泥祥云',
    previewAsset: 'assets/images/app_icons/icon_cinnabar.png',
    unlockRule: IconUnlockRule.tipSupporter,
  ),
];

/// 原生桌面图标能力边界。iOS 真机走 MethodChannel，测试可注入假实现。
abstract class AppIconPlatform {
  Future<bool> isSupported();
  Future<String?> getAlternateIconName();
  Future<void> setAlternateIconName(String? iconName);
}

class MethodChannelAppIconPlatform implements AppIconPlatform {
  const MethodChannelAppIconPlatform();

  static const MethodChannel _channel = MethodChannel('liuyao/app_icon');

  bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<bool> isSupported() async {
    if (!_isIos) return false;
    try {
      return await _channel.invokeMethod<bool>('isSupported') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<String?> getAlternateIconName() async {
    if (!_isIos) return null;
    try {
      final name = await _channel.invokeMethod<String>('getAlternateIconName');
      if (name == null || name.isEmpty) return null;
      return name;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> setAlternateIconName(String? iconName) async {
    if (!_isIos) return;
    await _channel.invokeMethod<void>('setAlternateIconName', {
      'iconName': iconName,
    });
  }
}

class AppIconService {
  AppIconService._();

  static final AppIconService instance = AppIconService._();

  static const selectedKey = 'selected_app_icon_id';

  AppIconPlatform _platform = const MethodChannelAppIconPlatform();

  final ValueNotifier<String> currentIconId = ValueNotifier<String>('default');

  bool _supported = false;
  bool get isSupported => _supported;

  AppIconOption get currentOption {
    final id = currentIconId.value;
    for (final option in appIconOptions) {
      if (option.id == id) return option;
    }
    return appIconOptions.first;
  }

  @visibleForTesting
  void debugUsePlatform(AppIconPlatform? platform) {
    _platform = platform ?? const MethodChannelAppIconPlatform();
    _supported = false;
    currentIconId.value = 'default';
  }

  Future<void> refresh() async {
    final supported = await _platform.isSupported();
    _supported = supported;
    if (!supported) {
      currentIconId.value = 'default';
      return;
    }
    final alternateName = await _platform.getAlternateIconName();
    final matched = _optionForIosIconName(alternateName);
    currentIconId.value = matched.id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(selectedKey, matched.id);
  }

  Future<void> select(AppIconOption option, {required int tipCount}) async {
    if (!option.isUnlocked(tipCount: tipCount)) {
      throw StateError('尚未解锁该桌面图标');
    }
    await _platform.setAlternateIconName(option.iosIconName);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(selectedKey, option.id);
    currentIconId.value = option.id;
  }

  static AppIconOption _optionForIosIconName(String? iosIconName) {
    final normalized = (iosIconName == null || iosIconName.isEmpty)
        ? null
        : iosIconName;
    for (final option in appIconOptions) {
      if (option.iosIconName == normalized) {
        return option;
      }
    }
    return appIconOptions.first;
  }
}

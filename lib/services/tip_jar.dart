import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 三档消耗型打赏。价格以商店返回为准，商店还没返回时用这里的标价。
class TipOffer {
  final String productId;
  final String fallbackPrice;
  final String line;
  final String stickerLine;
  final String baristaLine;
  final String assetPath;
  final String selectedAssetPath;

  const TipOffer({
    required this.productId,
    required this.fallbackPrice,
    required this.line,
    required this.stickerLine,
    required this.baristaLine,
    required this.assetPath,
    required this.selectedAssetPath,
  });
}

const tipOffers = [
  TipOffer(
    productId: 'com.loop.liuyao.tip.small',
    fallbackPrice: '¥6',
    line: '中杯',
    stickerLine: '我要这个小杯',
    baristaLine: '这是中杯',
    assetPath: 'assets/images/tip/tip_cup_small.png',
    selectedAssetPath: 'assets/images/tip/tip_cup_small_selected.png',
  ),
  TipOffer(
    productId: 'com.loop.liuyao.tip.medium',
    fallbackPrice: '¥18',
    line: '大杯',
    stickerLine: '我要这个中杯',
    baristaLine: '这是大杯',
    assetPath: 'assets/images/tip/tip_cup_medium.png',
    selectedAssetPath: 'assets/images/tip/tip_cup_medium_selected.png',
  ),
  TipOffer(
    productId: 'com.loop.liuyao.tip.large',
    fallbackPrice: '¥30',
    line: '超大杯',
    stickerLine: '我要这个大杯',
    baristaLine: '这是超大杯',
    assetPath: 'assets/images/tip/tip_cup_large.png',
    selectedAssetPath: 'assets/images/tip/tip_cup_large_selected.png',
  ),
];

enum TipPurchasePhase { idle, purchasing, canceled, failed, thanks }

class TipProduct {
  final TipOffer offer;
  final String price;
  final ProductDetails? details;

  const TipProduct({required this.offer, required this.price, this.details});
}

bool _isTipProduct(String productId) {
  return tipOffers.any((offer) => offer.productId == productId);
}

/// 本机累计打赏次数。可从 StoreKit 2 历史回读，也随学习数据备份一并导出/合入。
class TipLedger {
  TipLedger._();

  static const countKey = 'tip_count';
  static const handledKey = 'tip_handled_purchases';

  /// 本地打赏次数变化时递增，供「我的」等页面在后台历史同步后自动刷新。
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static Future<void>? _serial;

  static Future<T> _serialized<T>(Future<T> Function() action) async {
    final previous = _serial;
    final gate = Completer<void>();
    final current = gate.future;
    _serial = current;
    if (previous != null) {
      await previous;
    }
    try {
      return await action();
    } finally {
      if (identical(_serial, current)) {
        _serial = null;
      }
      gate.complete();
    }
  }

  static Future<int> count() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(countKey) ?? 0;
  }

  /// 同一笔购买只记一次。返回记账后的次数。
  static Future<int> record(String purchaseId) {
    return _serialized(() async {
      final prefs = await SharedPreferences.getInstance();
      final handled = List<String>.from(
        prefs.getStringList(handledKey) ?? const <String>[],
      );
      if (purchaseId.isNotEmpty && handled.contains(purchaseId)) {
        return prefs.getInt(countKey) ?? 0;
      }
      final next = (prefs.getInt(countKey) ?? 0) + 1;
      await prefs.setInt(countKey, next);
      if (purchaseId.isNotEmpty) {
        handled.add(purchaseId);
        await prefs.setStringList(handledKey, handled);
      }
      changes.value++;
      return next;
    });
  }

  /// 批量幂等补录历史交易 ID，已记录的会自动跳过。返回记账后的次数。
  static Future<int> recordAll(Iterable<String> purchaseIds) {
    return _serialized(() async {
      final prefs = await SharedPreferences.getInstance();
      final handled = List<String>.from(
        prefs.getStringList(handledKey) ?? const <String>[],
      );
      final seen = handled.toSet();
      var added = 0;
      for (final rawId in purchaseIds) {
        final id = rawId.trim();
        if (id.isEmpty || !seen.add(id)) continue;
        handled.add(id);
        added++;
      }
      final current = prefs.getInt(countKey) ?? 0;
      if (added == 0) return current;
      final next = current + added;
      await prefs.setInt(countKey, next);
      await prefs.setStringList(handledKey, handled);
      changes.value++;
      return next;
    });
  }

  /// 导出本地打赏记录，供学习数据备份附带。未打赏过时返回 null。
  static Future<Map<String, dynamic>?> exportData() async {
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(countKey) ?? 0;
    final handled = List<String>.from(
      prefs.getStringList(handledKey) ?? const <String>[],
    );
    if (count <= 0 && handled.isEmpty) return null;
    return {'count': count, 'handledPurchases': handled};
  }

  /// 合入备份里的打赏记录：按交易 ID 取并集，不重复计数，也不降低本地已有次数。
  /// 返回本地记录是否发生变化。
  static Future<bool> importData(Object? raw) {
    return _serialized(() async {
      if (raw is! Map) return false;
      final importedCountRaw = raw['count'];
      final importedCount = importedCountRaw is num
          ? importedCountRaw.toInt().clamp(0, 1 << 30)
          : 0;
      final importedHandledRaw = raw['handledPurchases'];
      final importedHandled = <String>[
        if (importedHandledRaw is List)
          for (final item in importedHandledRaw)
            if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
      if (importedCount == 0 && importedHandled.isEmpty) return false;

      final prefs = await SharedPreferences.getInstance();
      final localCount = prefs.getInt(countKey) ?? 0;
      final mergedHandled = List<String>.from(
        prefs.getStringList(handledKey) ?? const <String>[],
      );
      final seen = mergedHandled.toSet();
      var added = 0;
      for (final id in importedHandled) {
        if (seen.add(id)) {
          mergedHandled.add(id);
          added++;
        }
      }

      var nextCount = localCount + added;
      if (importedCount > nextCount) {
        nextCount = importedCount;
      }
      if (mergedHandled.length > nextCount) {
        nextCount = mergedHandled.length;
      }

      final changed = nextCount != localCount || added > 0;
      if (!changed) return false;
      await prefs.setInt(countKey, nextCount);
      await prefs.setStringList(handledKey, mergedHandled);
      if (nextCount != localCount) {
        changes.value++;
      }
      return true;
    });
  }
}

/// 商店边界。测试里换成假商店，真机走 StoreKit。
abstract class TipStore {
  Stream<List<PurchaseDetails>> get purchases;
  Future<bool> isAvailable();
  Future<ProductDetailsResponse> query(Set<String> ids);
  Future<void> buy(ProductDetails product);
  Future<void> finish(PurchaseDetails purchase);
  Future<List<String>> fetchHistoryIds();
}

class StoreKitTipStore implements TipStore {
  StoreKitTipStore([InAppPurchase? iap]) : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;

  @override
  Stream<List<PurchaseDetails>> get purchases => _iap.purchaseStream;

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<ProductDetailsResponse> query(Set<String> ids) =>
      _iap.queryProductDetails(ids);

  @override
  Future<void> buy(ProductDetails product) async {
    final started = await _iap.buyConsumable(
      purchaseParam: PurchaseParam(productDetails: product),
    );
    if (!started) {
      throw StateError('App Store 没有开始这笔购买');
    }
  }

  @override
  Future<void> finish(PurchaseDetails purchase) async {
    if (purchase.pendingCompletePurchase) {
      await _iap.completePurchase(purchase);
    }
  }

  /// 只读 StoreKit 2 `Transaction.all` 历史中的打赏订单 ID（iOS 18+ 配合 Info.plist 可含消耗型）。
  /// 不弹窗、不调用 finish，任何异常静默忽略以免影响启动或购买。
  @override
  Future<List<String>> fetchHistoryIds() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return const [];
    }
    if (!InAppPurchaseStoreKitPlatform.isStoreKit2Enabled) {
      return const [];
    }
    try {
      final transactions = await SK2Transaction.transactions();
      final ids = <String>[];
      for (final txn in transactions) {
        if (!_isTipProduct(txn.productId)) continue;
        if (isRevokedTransactionJson(txn.jsonRepresentation)) continue;
        if (txn.id.isNotEmpty) {
          ids.add(txn.id);
        }
      }
      return ids;
    } catch (error) {
      debugPrint('同步历史打赏记录失败: $error');
      return const [];
    }
  }

  @visibleForTesting
  static bool isRevokedTransactionJson(String? jsonRepresentation) {
    if (jsonRepresentation == null || jsonRepresentation.isEmpty) {
      return false;
    }
    try {
      final decoded = jsonDecode(jsonRepresentation);
      if (decoded is Map) {
        return decoded['revocationDate'] != null;
      }
    } catch (_) {
      // 无法解析时不误杀有效交易
    }
    return false;
  }
}

class TipCheckout extends ChangeNotifier {
  TipCheckout({TipStore? store}) : _store = store ?? StoreKitTipStore();

  final TipStore _store;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  List<TipProduct> products = [
    for (final offer in tipOffers)
      TipProduct(offer: offer, price: offer.fallbackPrice),
  ];
  TipPurchasePhase phase = TipPurchasePhase.idle;
  String? message;
  int tipCount = 0;
  bool storeReady = false;

  Future<void> start() async {
    tipCount = await TipLedger.count();
    try {
      final historyIds = await _store.fetchHistoryIds();
      if (historyIds.isNotEmpty) {
        tipCount = await TipLedger.recordAll(historyIds);
      }
    } catch (error) {
      debugPrint('同步历史打赏记录失败: $error');
    }
    try {
      _sub ??= _store.purchases.listen(
        _onPurchases,
        onError: (Object error) {
          phase = TipPurchasePhase.failed;
          message = '购买没有完成，请稍后再试。';
          notifyListeners();
        },
      );
      storeReady = await _store.isAvailable();
      if (!storeReady) {
        message = '现在连不上 App Store，稍后再试。';
        notifyListeners();
        return;
      }
      final response = await _store.query({
        for (final offer in tipOffers) offer.productId,
      });
      final byId = {for (final item in response.productDetails) item.id: item};
      products = [
        for (final offer in tipOffers)
          TipProduct(
            offer: offer,
            price: byId[offer.productId]?.price ?? offer.fallbackPrice,
            details: byId[offer.productId],
          ),
      ];
      if (response.productDetails.isEmpty) {
        message = '打赏商品还没准备好，稍后再试。';
      }
    } catch (error) {
      storeReady = false;
      message = '现在连不上 App Store，稍后再试。';
      debugPrint('打赏商品加载失败: $error');
    }
    notifyListeners();
  }

  Future<void> buy(TipProduct product) async {
    if (phase == TipPurchasePhase.purchasing) return;
    final details = product.details;
    if (details == null) {
      phase = TipPurchasePhase.failed;
      message = '这档打赏暂时买不了，稍后再试。';
      notifyListeners();
      return;
    }
    phase = TipPurchasePhase.purchasing;
    message = '正在打开 App Store…';
    notifyListeners();
    try {
      await _store.buy(details);
    } catch (error) {
      phase = TipPurchasePhase.failed;
      message = '购买没有完成，请稍后再试。';
      notifyListeners();
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (!_isTipProduct(purchase.productID)) {
        continue;
      }
      switch (purchase.status) {
        case PurchaseStatus.pending:
          phase = TipPurchasePhase.purchasing;
          message = '正在等待 App Store 确认…';
        case PurchaseStatus.canceled:
          phase = TipPurchasePhase.canceled;
          message = '已取消，没有扣款。';
          await _store.finish(purchase);
        case PurchaseStatus.error:
          phase = TipPurchasePhase.failed;
          message = '购买没有完成，请稍后再试。';
          await _store.finish(purchase);
        case PurchaseStatus.purchased:
          final id = purchase.purchaseID ?? purchase.productID;
          tipCount = await TipLedger.record(id);
          phase = TipPurchasePhase.thanks;
          message = '谢谢你，爻爻记住了';
          await _store.finish(purchase);
        case PurchaseStatus.restored:
          // 消耗型打赏不能恢复，也不该再记一次。
          await _store.finish(purchase);
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// 启动时收掉上次没完成的消耗型购买，并静默同步 StoreKit 2 历史打赏记录。
class TipJarRecovery {
  TipJarRecovery._();

  static StreamSubscription<List<PurchaseDetails>>? _sub;

  static Future<void> start({TipStore? store}) async {
    final tipStore = store ?? StoreKitTipStore();
    _sub ??= tipStore.purchases.listen((purchases) async {
      for (final purchase in purchases) {
        if (!_isTipProduct(purchase.productID)) {
          continue;
        }
        if (purchase.status == PurchaseStatus.purchased) {
          await TipLedger.record(purchase.purchaseID ?? purchase.productID);
        }
        if (purchase.status != PurchaseStatus.pending) {
          await tipStore.finish(purchase);
        }
      }
    });
    await syncHistory(store: tipStore);
  }

  /// 从 StoreKit 2 交易历史补录本机缺失的打赏次数（仅只读同步，失败静默）。
  static Future<int> syncHistory({TipStore? store}) async {
    final tipStore = store ?? StoreKitTipStore();
    try {
      final ids = await tipStore.fetchHistoryIds();
      if (ids.isNotEmpty) {
        return await TipLedger.recordAll(ids);
      }
    } catch (error) {
      debugPrint('同步历史打赏记录失败: $error');
    }
    return TipLedger.count();
  }
}

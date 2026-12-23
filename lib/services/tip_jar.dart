import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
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

/// 本机累计打赏次数。不进同步，也不解锁内容。
class TipLedger {
  TipLedger._();

  static const countKey = 'tip_count';
  static const handledKey = 'tip_handled_purchases';

  static Future<int> count() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(countKey) ?? 0;
  }

  /// 同一笔购买只记一次。返回记账后的次数。
  static Future<int> record(String purchaseId) async {
    final prefs = await SharedPreferences.getInstance();
    final handled = prefs.getStringList(handledKey) ?? <String>[];
    if (purchaseId.isNotEmpty && handled.contains(purchaseId)) {
      return prefs.getInt(countKey) ?? 0;
    }
    final next = (prefs.getInt(countKey) ?? 0) + 1;
    await prefs.setInt(countKey, next);
    if (purchaseId.isNotEmpty) {
      handled.add(purchaseId);
      await prefs.setStringList(handledKey, handled);
    }
    return next;
  }
}

/// 商店边界。测试里换成假商店，真机走 StoreKit。
abstract class TipStore {
  Stream<List<PurchaseDetails>> get purchases;
  Future<bool> isAvailable();
  Future<ProductDetailsResponse> query(Set<String> ids);
  Future<void> buy(ProductDetails product);
  Future<void> finish(PurchaseDetails purchase);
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
      if (!tipOffers.any((offer) => offer.productId == purchase.productID)) {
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

/// 启动时收掉上次没完成的消耗型购买，避免商店反复重投。
class TipJarRecovery {
  TipJarRecovery._();

  static StreamSubscription<List<PurchaseDetails>>? _sub;

  static Future<void> start({TipStore? store}) async {
    final tipStore = store ?? StoreKitTipStore();
    _sub ??= tipStore.purchases.listen((purchases) async {
      for (final purchase in purchases) {
        if (!tipOffers.any((offer) => offer.productId == purchase.productID)) {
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
  }
}

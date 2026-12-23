import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:liuyao/main.dart';
import 'package:liuyao/services/tip_jar.dart';
import 'package:liuyao/widgets/coinny.dart';
import 'package:liuyao/widgets/tip_jar_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeTipStore implements TipStore {
  FakeTipStore({this.available = true, this.products = const []});

  final bool available;
  final List<ProductDetails> products;
  final _controller = StreamController<List<PurchaseDetails>>.broadcast();
  final finished = <String>[];
  String? boughtId;

  @override
  Stream<List<PurchaseDetails>> get purchases => _controller.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> query(Set<String> ids) async {
    return ProductDetailsResponse(
      productDetails: products,
      notFoundIDs: [
        for (final id in ids)
          if (products.every((item) => item.id != id)) id,
      ],
    );
  }

  @override
  Future<void> buy(ProductDetails product) async {
    boughtId = product.id;
  }

  @override
  Future<void> finish(PurchaseDetails purchase) async {
    finished.add(purchase.productID);
  }

  void emit(PurchaseDetails purchase) => _controller.add([purchase]);

  Future<void> close() => _controller.close();
}

ProductDetails _details(String id, String price) {
  return ProductDetails(
    id: id,
    title: id,
    description: id,
    price: price,
    rawPrice: 6,
    currencyCode: 'CNY',
  );
}

PurchaseDetails _purchase(
  String id,
  PurchaseStatus status, {
  String? purchaseId,
}) {
  return PurchaseDetails(
    purchaseID: purchaseId ?? 'txn-$id',
    productID: id,
    verificationData: PurchaseVerificationData(
      localVerificationData: 'local',
      serverVerificationData: 'server',
      source: 'test',
    ),
    transactionDate: '0',
    status: status,
  )..pendingCompletePurchase = status != PurchaseStatus.pending;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Coinny.animationsEnabled = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('同一笔打赏只记一次', () async {
    expect(await TipLedger.record('txn-1'), 1);
    expect(await TipLedger.record('txn-1'), 1);
    expect(await TipLedger.record('txn-2'), 2);
    expect(await TipLedger.count(), 2);
  });

  test('购买成功会记账，取消和失败不记账，恢复不适用于消耗型', () async {
    final store = FakeTipStore(
      products: [
        _details('com.loop.liuyao.tip.small', '¥6.00'),
        _details('com.loop.liuyao.tip.medium', '¥18.00'),
        _details('com.loop.liuyao.tip.large', '¥30.00'),
      ],
    );
    final checkout = TipCheckout(store: store);
    await checkout.start();
    expect(checkout.products.map((item) => item.price), [
      '¥6.00',
      '¥18.00',
      '¥30.00',
    ]);

    await checkout.buy(checkout.products.first);
    expect(checkout.phase, TipPurchasePhase.purchasing);
    expect(store.boughtId, 'com.loop.liuyao.tip.small');

    store.emit(_purchase('com.loop.liuyao.tip.small', PurchaseStatus.canceled));
    await Future<void>.delayed(Duration.zero);
    expect(checkout.phase, TipPurchasePhase.canceled);
    expect(await TipLedger.count(), 0);

    store.emit(_purchase('com.loop.liuyao.tip.small', PurchaseStatus.error));
    await Future<void>.delayed(Duration.zero);
    expect(checkout.phase, TipPurchasePhase.failed);
    expect(await TipLedger.count(), 0);

    store.emit(_purchase('com.loop.liuyao.tip.small', PurchaseStatus.restored));
    await Future<void>.delayed(Duration.zero);
    expect(await TipLedger.count(), 0);
    expect(checkout.phase, isNot(TipPurchasePhase.thanks));

    store.emit(
      _purchase('com.loop.liuyao.tip.medium', PurchaseStatus.purchased),
    );
    await Future<void>.delayed(Duration.zero);
    expect(checkout.phase, TipPurchasePhase.thanks);
    expect(checkout.message, '谢谢你，爻爻记住了');
    expect(await TipLedger.count(), 1);

    checkout.dispose();
    await store.close();
  });

  testWidgets('我的页底部能打开三档打赏', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('请爻爻喝杯茶'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('请爻爻喝杯茶'));
    await tester.pumpAndSettle();
    expect(find.text('请爻爻喝杯茶'), findsOneWidget);
    expect(find.text('随意就好，不影响学习。'), findsOneWidget);

    await tester.tap(find.text('请爻爻喝杯茶'));
    await tester.pumpAndSettle();

    final smallCup = find.bySemanticsLabel('中杯');
    final mediumCup = find.bySemanticsLabel('大杯');
    final largeCup = find.bySemanticsLabel('超大杯');
    expect(smallCup, findsOneWidget);
    expect(mediumCup, findsOneWidget);
    expect(largeCup, findsOneWidget);
    expect(
      tester.getCenter(smallCup).dx,
      lessThan(tester.getCenter(mediumCup).dx),
    );
    expect(
      tester.getCenter(mediumCup).dx,
      lessThan(tester.getCenter(largeCup).dx),
    );

    // 默认选中中间杯：顾客贴纸「我要这个中杯」，店员气泡纠正「这是大杯」，停留后自动淡出
    expect(find.text('我要这个中杯'), findsOneWidget);
    expect(find.text('这是大杯'), findsOneWidget);
    expect(find.text('请喝这杯 · ¥18'), findsOneWidget);
    expect(find.text('¥6'), findsNothing);
    expect(find.text('¥30'), findsNothing);
    expect(find.text('恢复购买'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();
    expect(find.text('这是大杯'), findsNothing);

    // 第 1 次切左杯：顾客「我要这个小杯」↔ 店员「这是中杯」
    await tester.tap(smallCup);
    await tester.pumpAndSettle();
    expect(find.text('我要这个小杯'), findsOneWidget);
    expect(find.text('这是中杯'), findsOneWidget);
    expect(find.text('请喝这杯 · ¥6'), findsOneWidget);

    // 第 2 次切右杯：顾客「我要这个大杯」↔ 店员「这是超大杯」
    await tester.tap(largeCup);
    await tester.pumpAndSettle();
    expect(find.text('我要这个大杯'), findsOneWidget);
    expect(find.text('这是超大杯'), findsOneWidget);
    expect(find.text('请喝这杯 · ¥30'), findsOneWidget);

    // 第 3 次切回中杯：店员再纠正最后一次「这是大杯」
    await tester.tap(mediumCup);
    await tester.pumpAndSettle();
    expect(find.text('这是大杯'), findsOneWidget);

    // 第 4 次再切左杯：店员放弃挣扎「…您说是啥就是啥」
    await tester.tap(smallCup);
    await tester.pumpAndSettle();
    expect(find.text('…您说是啥就是啥'), findsOneWidget);

    // 第 5 次继续切杯：店员彻底闭嘴不再弹窗
    await tester.tap(mediumCup);
    await tester.pumpAndSettle();
    expect(find.text('这是大杯'), findsNothing);
    expect(find.text('…您说是啥就是啥'), findsNothing);
  });

  testWidgets('已经打赏过的老熟客打开弹窗时不主动弹纠正气泡', (tester) async {
    SharedPreferences.setMockInitialValues({TipLedger.countKey: 2});
    final store = FakeTipStore();
    final checkout = TipCheckout(store: store);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TipJarSheet(checkout: checkout)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('我要这个中杯'), findsOneWidget);
    expect(find.text('这是大杯'), findsNothing);
    expect(find.textContaining('已请 2 次'), findsOneWidget);

    checkout.dispose();
    await store.close();
  });

  testWidgets('打赏成功后 Coinny 道谢', (tester) async {
    final store = FakeTipStore(
      products: [_details('com.loop.liuyao.tip.small', '¥6.00')],
    );
    final checkout = TipCheckout(store: store);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TipJarSheet(checkout: checkout)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('中杯'));
    await tester.pumpAndSettle();
    expect(find.text('请喝这杯 · ¥6.00'), findsOneWidget);

    await tester.tap(find.text('请喝这杯 · ¥6.00'));
    await tester.pump();
    expect(find.text('正在打开 App Store…'), findsOneWidget);

    store.emit(
      _purchase('com.loop.liuyao.tip.small', PurchaseStatus.purchased),
    );
    await tester.pumpAndSettle();

    expect(find.text('谢谢你，爻爻记住了'), findsOneWidget);
    expect(find.byType(Coinny), findsOneWidget);
    expect(await TipLedger.count(), 1);

    checkout.dispose();
    await store.close();
  });
}

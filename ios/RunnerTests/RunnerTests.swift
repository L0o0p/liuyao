import StoreKit
import StoreKitTest
import XCTest

class RunnerTests: XCTestCase {
  private var session: SKTestSession?

  func testExample() {
    // If you add code to the Runner application, consider adding tests here.
    // See https://developer.apple.com/documentation/xctest for more information about using XCTest.
  }

  @MainActor
  func testStoreKitBuysSmallTip() async throws {
    let url = try XCTUnwrap(
      Bundle(for: RunnerTests.self).url(forResource: "TipJar", withExtension: "storekit")
        ?? Bundle.main.url(forResource: "TipJar", withExtension: "storekit"),
      "找不到 TipJar.storekit"
    )
    let session = try SKTestSession(contentsOf: url)
    session.disableDialogs = true
    session.clearTransactions()
    self.session = session

    let products = try await Product.products(for: [
      "com.loop.liuyao.tip.small",
      "com.loop.liuyao.tip.medium",
      "com.loop.liuyao.tip.large",
    ])
    XCTAssertEqual(
      Set(products.map(\.id)),
      [
        "com.loop.liuyao.tip.small",
        "com.loop.liuyao.tip.medium",
        "com.loop.liuyao.tip.large",
      ],
      "StoreKit 配置应返回三档打赏"
    )
    let product = try XCTUnwrap(products.first { $0.id == "com.loop.liuyao.tip.small" })

    if #available(iOS 17.0, *) {
      try await session.buyProduct(identifier: product.id)
    } else {
      let result = try await product.purchase()
      guard case .success = result else {
        XCTFail("购买没有成功")
        return
      }
    }
    let transaction = try XCTUnwrap(session.allTransactions().last)
    XCTAssertEqual(transaction.productIdentifier, "com.loop.liuyao.tip.small")
  }
}

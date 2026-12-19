# iOS 打包和发 TestFlight

## 打包前必须检查
- **Xcode / iOS SDK 版本**：App Store Connect 从 2027 年 4 月起只接受 iOS 27 SDK（Xcode 27）及以上打的包（警告码 90725）。打包前运行 `xcodebuild -version` 和 `xcodebuild -showsdks | grep iphoneos`：
  - 已装 Xcode 27+：用它打包（`sudo xcode-select -s /Applications/Xcode-27*.app` 或给命令加 `DEVELOPER_DIR=...`）。
  - 只有 Xcode 26.x：2027 年 4 月前仍可上传，但要提醒用户；2027 年 4 月起不要打包，先让用户安装 Xcode 27。
  - 2026-11 时这台机器只有 `/Applications/Xcode-26.5.app`（当前选中）和 `/Applications/Xcode.app`（16.4）。
- **Flutter 版本**：`.fvmrc` 固定 3.35.4，但 fvm 里没装；以往的包都是用 `/Users/loopshen/flutter`（3.49 beta）打的。打包前确认用哪个，并告诉用户。

## 以往的规范
- 每个版本单独一个 worktree：`../liuyao-ipa-<版本号去掉点>`，例如 1.0.3 → `../liuyao-ipa-103`，detached 到要发的提交。
- 版本号在打包时传入，`pubspec.yaml` 里的 version 不改：
  `flutter build ipa --release --build-name <x.y.z> --build-number <n> --export-options-plist=<上一个包的 ExportOptions.plist>`
- ExportOptions：`method=app-store-connect`、`signingStyle=automatic`、`teamID=Z435PAGW28`。
- 产物：`<worktree>/build/ios/ipa/liuyao.ipa`。解包确认版本号、Apple Distribution 签名、App Store 描述文件和新资源都在。
- tag：附注标签，名字和说明都是 `<版本>+<构建号>`，例如 `git tag -a 1.0.3+1 -m "1.0.3+1" <提交>`。只打在本地，推送前问用户。
- 不替用户上传，给出 ipa 路径，让用户用 Transporter 或 `xcrun altool` 上传。

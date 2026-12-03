# 本地构建说明（zNook）

上游 Nook 的默认配置是给原作者自己的发布流水线用的：签名身份是 `Apple Development`、
`DEVELOPMENT_TEAM` 是作者的团队、entitlements 里带两项必须有 provisioning profile 的能力。
直接照 README 构建会遇到签名错误。下面这套参数是**本机自用构建**实测可行的配方。

## 前置条件

| 项 | 要求 | 说明 |
|---|---|---|
| macOS | 15.6+ | 上游 `MACOSX_DEPLOYMENT_TARGET = 15.5` |
| 芯片 | Apple Silicon | 内置 `adblock-rust` 只有 arm64 slice |
| Xcode | 26+ | 本机 27.2 |
| Metal Toolchain | **必须** | Xcode 26 起不再内置；`Project/Onboarding` 里有一个 `.metal` 着色器（文件系统同步组会把它编进 target） |

```bash
xcodebuild -downloadComponent MetalToolchain   # 约 838 MB
xcrun metal --version                          # 验证
```

## 为什么要偏离上游的签名配置

1. **entitlements 会挡住签名**。`Nook/Nook.entitlements` 里有：

   - `com.apple.developer.aps-environment`（推送）
   - `com.apple.developer.authentication-services.autofill-credential-provider`（自动填充凭据）

   这两项属于「受限能力」，必须有苹果开发团队的 provisioning profile 才能签；
   否则报 `entitlements that require signing with a development certificate`。
   自编译版本用不到它们（推送对本地构建没有意义），所以本地构建改用
   `scripts/Nook-Local.entitlements`：保留 Apple 事件自动化、麦克风、摄像头、PIPAgent 例外，
   去掉上述两项。

2. **签名一律用 ad-hoc**（`CODE_SIGN_IDENTITY="-"`）。本机没有可用于开发签名的团队证书，
   ad-hoc 足够本地运行，且 `codesign -dv` 会显示 `Signature=adhoc`、`TeamIdentifier=not set`。

3. **bundle id 必须隔离**。上游是 `com.gstudios.nook`，和 `/Applications/Nook.app` 撞车 ——
   会抢 LaunchServices 注册、还可能混用标签数据。构建时覆盖为 `io.github.zilongyang.zNook`。

4. **SwiftPM 拉包需要代理**。国内直连 GitHub 只有 30 KB/s 级，`Sparkle` 这种大包会卡死；
   Clash 在 `127.0.0.1:7890`，用 `https_proxy` 环境变量提速（实测约 3 倍，且不卡）。

## 构建命令

```bash
cd ~/zWork/ai/zNook

https_proxy=http://127.0.0.1:7890 \
http_proxy=http://127.0.0.1:7890 \
ALL_PROXY=http://127.0.0.1:7890 \
xcodebuild -project Nook.xcodeproj -scheme Nook -configuration Debug \
  -derivedDataPath build \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=YES CODE_SIGNING_ALLOWED=YES \
  CODE_SIGN_ENTITLEMENTS="$PWD/scripts/Nook-Local.entitlements" \
  PRODUCT_BUNDLE_IDENTIFIER="io.github.zilongyang.zNook" \
  build
```

> `CODE_SIGN_ENTITLEMENTS` 必须写**绝对路径**：这个设置会传给所有 target（含 SwiftPM 包），
> 相对路径会按各子工程目录解析而找不到文件。

产物：`build/Build/Products/Debug/zNook.app`

## 运行

```bash
open build/Build/Products/Debug/zNook.app
```

## 名字

macOS target 已改名为 `zNook`（`PRODUCT_NAME = zNook`、`INFOPLIST_KEY_CFBundleDisplayName = zNook`），
菜单栏、窗口标题、Dock、可执行文件名统一为 zNook。iOS target 保持 `Nook` 未动。

这么改不只是为了区分：上游仓库有 `TRADEMARK.md`，**对外分发的 fork 不能继续使用 "Nook" 这个名字和图标**。

## 已知与本机环境相关的坑

- **`xcodebuild` 需要完整文件系统权限**。它在包解析阶段会往 `$TMPDIR`（`/var/folders/.../C/clang/ModuleCache`）
  写 clang 模块缓存，受限沙箱下报 `unable to open output file ... 'Operation not permitted'`，
  且 `CLANG_MODULE_CACHE_PATH` / `TMPDIR` 覆盖都不生效。
- 首次构建要拉 8 个远程 Swift 包（Chronicle、Sparkle、FaviconFinder、Garnish、LRUCache、
  swift-atomics、swift-log 等），务必带代理。

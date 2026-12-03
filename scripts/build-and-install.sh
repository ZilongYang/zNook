#!/usr/bin/env bash
#
# 编译 zNook 并安装到 /Applications。
#
# 用法：
#   bash scripts/build-and-install.sh              # Debug 构建 + 安装 + 启动
#   bash scripts/build-and-install.sh --no-launch  # 只构建安装，不启动
#   CONFIG=Release bash scripts/build-and-install.sh
#
# 这套参数是「本机自用」专用的，和上游 README 的构建方式有四处不同，
# 原因写在 docs/BUILD-LOCAL.md 里，简要说就是：
#   1. ad-hoc 签名（本机没有可用于开发签名的团队证书）
#   2. 本地 entitlements（去掉两项必须有 provisioning profile 的能力）
#   3. bundle id 覆盖成 io.github.zilongyang.zNook（避免和已装的 Nook 撞车）
#   4. 拉 Swift 包时走 Clash 代理（直连 GitHub 只有 30 KB/s 级，Sparkle 会卡死）
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${CONFIG:-Debug}"
APP_NAME="zNook"
BUNDLE_ID="io.github.zilongyang.zNook"
BUILD_DIR="$ROOT/build"
LOG="$BUILD_DIR/build.log"
INSTALL_PATH="/Applications/${APP_NAME}.app"

LAUNCH=1
for arg in "$@"; do
    case "$arg" in
        --no-launch) LAUNCH=0 ;;
        *) echo "未知参数: $arg" >&2; exit 2 ;;
    esac
done

cd "$ROOT"

# --- 代理 -------------------------------------------------------------------
# 只有在 127.0.0.1:7890 真的在监听时才注入，否则会让本来直连能通的网络变死。
if nc -z 127.0.0.1 7890 2>/dev/null; then
    export https_proxy=http://127.0.0.1:7890
    export http_proxy=http://127.0.0.1:7890
    export ALL_PROXY=http://127.0.0.1:7890
    echo "▸ 检测到 Clash 代理，拉包走代理"
else
    echo "▸ 未检测到代理，直连拉包（慢但可用）"
fi

# --- 1. 退出正在运行的实例 --------------------------------------------------
# 不退出的话，替换 .app 时可能被占用，LaunchServices 也可能继续指向旧进程。
if pgrep -f "/Applications/${APP_NAME}.app/Contents/MacOS/${APP_NAME}" >/dev/null 2>&1; then
    echo "▸ 退出正在运行的 ${APP_NAME}"
    osascript -e "tell application \"${APP_NAME}\" to quit" >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8; do
        pgrep -f "/Applications/${APP_NAME}.app/Contents/MacOS/${APP_NAME}" >/dev/null 2>&1 || break
        sleep 0.5
    done
    pkill -f "/Applications/${APP_NAME}.app/Contents/MacOS/${APP_NAME}" 2>/dev/null || true
fi

# --- 2. 构建 ----------------------------------------------------------------
mkdir -p "$BUILD_DIR"
echo "▸ 开始构建（${CONFIG}）…"
set +e
xcodebuild -project Nook.xcodeproj -scheme Nook -configuration "$CONFIG" \
    -derivedDataPath "$BUILD_DIR" \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_REQUIRED=YES \
    CODE_SIGNING_ALLOWED=YES \
    CODE_SIGN_ENTITLEMENTS="$ROOT/scripts/Nook-Local.entitlements" \
    PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
    build > "$LOG" 2>&1
STATUS=$?
set -e

if [ $STATUS -ne 0 ]; then
    echo "✗ 构建失败，错误如下（完整日志：$LOG）："
    grep -E "error:" "$LOG" | grep -viE "CoreSimulator|Simulator device" | sed 's/^/    /' | head -20
    exit 1
fi
echo "✓ 构建成功"

BUILT_APP="$BUILD_DIR/Build/Products/${CONFIG}/${APP_NAME}.app"
if [ ! -d "$BUILT_APP" ]; then
    echo "✗ 没找到产物：$BUILT_APP" >&2
    exit 1
fi

# --- 3. 安装 ----------------------------------------------------------------
echo "▸ 安装到 $INSTALL_PATH"
rm -rf "$INSTALL_PATH"
ditto "$BUILT_APP" "$INSTALL_PATH"
# ditto 会保留构建时的时间戳，导致 Finder/系统设置里的图标缓存不刷新。
touch "$INSTALL_PATH"

echo "✓ 已安装"
echo "  版本：$(plutil -extract CFBundleShortVersionString raw "$INSTALL_PATH/Contents/Info.plist" 2>/dev/null || echo '?')"
echo "  签名：$(codesign -dv --verbose=2 "$INSTALL_PATH" 2>&1 | grep -E '^Signature=' | cut -d= -f2)"

# --- 4. 启动 ----------------------------------------------------------------
if [ $LAUNCH -eq 1 ]; then
    echo "▸ 启动"
    open "$INSTALL_PATH"
fi

echo
echo "完成。以后重建只需要跑：bash scripts/build-and-install.sh"

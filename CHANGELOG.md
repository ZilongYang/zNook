# Changelog

## 1.8.3

### Added

- 同步上游 Nook v1.8.1：外观设置新增 App 图标选择（23 个图标，默认保留 zNook 自有图标，界面文案已中文化）

### Fixed

- 同步上游 Nook v1.8.1：修复顶栏双击缩放执行两次
- 同步上游 Nook v1.8.1：全屏窗口在正确的显示器上重新全屏

## 1.8.2

### zNook

- 修复后台打开 YouTube 链接（Cmd+单击 / 中键）切过去不能自动播放的问题：Allow All 时显式按 WebKit 策略放行
- 可见后重试遇到 AbortError 时等待媒体就绪并退避重试
- 页面静音回退时原生重试恢复声音
- Stop Media with Sound / Never Auto-Play 仍保持拦截

## 1.8.1

### zNook

- App 界面支持简体中文，跟随系统语言（英文 Base + zh-Hans，共 1451 条文案）
- 相机、麦克风权限说明提供中文翻译
- TabSwitcher 硬编码中文改回英文 Base 并补充中文翻译
- 新增 LocalizationCheck 本地化审计并接入 `scripts/run-checks.sh`
- 统一界面省略号为 `…`，窗口检查断言兼容中英文

## 1.8.0

### Added

- 可按时间清除历史，Shift 点击选择范围
- 下载可取消，Library 中显示进度与剩余时间
- Tabs & History 支持 AI 查找 (#453)
- Cmd-T 可运行扩展 (#450)
- Cmd-T 内置计算器，以 = 结尾 (#451)
- Look It Up 支持独立搜索模型 (#452)
- 可在扩展提示中允许其访问所有网站
- 新增 Rapid-MLX 本地 AI provider (#448)

### Changed

- 重新打开窗口时恢复全屏
- 后台打开的链接立即加载 (#447)
- Cmd-T 输入与侧栏滚动更流畅

### Ad Blocker

- 修复启动时打开的标签页中的 YouTube 广告
- 恶意列表恢复更新
- 减少误拦
- 列表更新占用更少 CPU 与磁盘

### Fixed

- 扩展每次重启重复索要同一站点权限 (#442)
- Bitwarden 内联菜单 (#434)
- 中键误在当前标签加载链接 (#433)
- 侧栏在右时窗口按钮遮挡顶栏 (#449)
- Cmd-T 打开时滑动切换空间 (#446)
- 快速滑动落错空间 (#445)
- 自定义快捷键 F1-F12 (#439)
- 非拖拽时 Favorites 空框 (#437)
- 一次性登录链接提前失效
- 隐藏标签占用音频输出
- 其他问题

### zNook

- Ctrl+Tab 后台打开的标签按打开顺序排列
- 关闭后台打开的标签后落到下一个待打开标签
- 中键 / Cmd+单击后台打开 YouTube，切过去自动播放
- 启动恢复的页签可用 Ctrl+Tab 切换

### Thanks

- @autaut03, @lucasfth, @raullenchai

## 1.7.0

### Added

- Look It Up, early alpha. Inspired by Arc Search and some of TBC's initial demo videos
- Cmd-T lists open tabs and finds them as you type (#429)
- Error page when a site fails to load
- Extensions per profile, shared or separate (#420)
- Auto-Play and sidebar video per site (#384)
- Extensions step in import, Web Store or Safari version (#417)

### Ad Blocker

- Hide rules for specific sites work
- Bad rules fixed without an app update
- Faster navigation (#428)

### Fixed

- Back on tabs opened by Air Traffic Control
- Translate picks the right language more often
- First launch hiding other apps (#425)
- HTTP fallback when HTTPS has a bad certificate (#424)
- Failed extension updates keep the old version
- 1Password extension (#419)
- Extensions freezing large spaces (#423)
- Bugs

### Thanks

- @autaut03, @MyroslavRepin, @HelloAlexPan

## 1.6.1

### Fixed

- Ad blocker hiding buttons and links on some sites
- Dragging text within a page
- Space swipe with Swipe between pages off

## 1.6.0

### Added

- More store extensions work, extension pages open in tabs
- Extension sign-in without a window
- Consent sheet lists extra extension permissions
- Assistant toggle in Settings

### Changed

- Tabs and favorites select on press
- Hover highlights show at once
- Smoother page loads

### Fixed

- Escape stays in the page in full screen
- Cmd-Z undoes typing
- Address follows in-page Back
- Older extension installs keep their data
- Updated extensions keep their background
- Bugs

## 1.5.0

### Added

- Archive for closed tabs, auto-archive
- Select several tabs and act on them together
- Site Settings in the address bar
- Arc import brings archived tabs and Air Traffic Control rules
- Extensions in private windows, per extension
- nook:// links for launchers
- Cmd-D pins a tab, Cmd-. stops loading, Close All Above
- Collapse and expand all folders

### Changed

- Zoom remembered per site
- Option to open links as plain tabs
- Mouse back and forward switch spaces
- Space title folds the pinned tabs
- Ad blocker on for new installs
- Reddit Hot on the Following feed, and faster
- Smaller download

### Fixed

- Clear keeps the current tab
- No beep on keys a page ignores
- Favicons for apps sharing one host
- Bugs

### Thanks

- @autaut03, @aaravk7, @MontaraGroup

## 1.4.0

### Added

- Space themes with colors, texture and light or dark
- Space icons and emoji
- Library: swipe past the first space
- Control-Tab switches between recent tabs
- Download history and previews
- Tidy Downloads
- Link previews on Shift-hover
- Boosts
- Portrait capture
- Developer Mode per site

### Changed

- Sidebar snaps to its default width, drag to hide
- Address bar edits in place
- Split view panes resize
- Tidier tab titles
- Pages scroll at 120 Hz
- Smoother space switching

### Fixed

- Microphone and camera for websites
- Bugs

### Thanks

- @Fenrur, @AbdulRehman-18, @autaut03, @QusaiiSaleem

## 1.3.0

### Added

- Profiles: spaces can share logins
- Ctrl+1 to 9 switch spaces, new Spaces menu
- Fuller page context menu
- Arc import keeps folders, order, favorites, colors and extensions

### Changed

- Next and Previous Space on Cmd+Opt+arrows
- Cleaner Shortcuts settings
- Runs on macOS 15.5 again

### Fixed

- MCP tools with OpenAI-compatible providers
- Bugs

### Thanks

- @zannagh, @QusaiiSaleem, @Fenrur, @sean0407

## 1.2.4

### Added

- Reddit feeds sort by Hot

### Fixed

- Bitwarden popup not opening
- Bugs

## 1.2.3

### Added

- Pull Requests live folder for GitHub
- Pull request card on GitHub favorites
- Seek bar and time on the PiP player

### Changed

- Command bar: top row is what Return does, better matching
- Air Traffic Control rules cover subdomains
- Floating video remembers its size and place
- Pages ask before opening another app

### Fixed

- PiP controls not showing until clicked
- Outside links to a routed site opening in the mini window
- Bugs

## 1.2.2

### Changed

- Faster Launch (up to 3x faster in testing)
- Background tabs use less memory
- Escape closes Peek
- Performance pass: memory, CPU and energy measured against other browsers

### Fixed

- Escape leaving full screen
- High CPU on some sites
- Pinned tab reset arrow moving on hover
- Bugs

## 1.2.1

### Added

- Return to Tab button on PiP and the media bar

### Changed

- Removed LiquidGlass styling. It did not match our calm browser philosophy.
- Improved Spaces switch speed and loading logic.
- Settings sidebar redesigned
- YouTube and Social Media merged into Tweaks

### Fixed

- Favicons not updating when a site changes its icon
- Crash when swiping to a space with a split view
- Bugs

## 1.2.0

### Added

- Links skip redirect pages
- Ad-blocked pages tell you they are blocked and allow you to access anyway
- Going back on a linked tab returns you to the previous tab
- Dragging PiP video into sidebar docks it

### Changed

- Liquid Glass styling
- PiP controls moved to page menu
- Sleeping tabs keep history

### Fixed

- YouTube detecting ad blocker
- X hiding posts with videos
- Password managers not working in Peek and mini
- Bugs

## 1.1.1

### Added

- Ask Nook, the AI chat in the sidebar, can run on Apple Intelligence on your Mac with no API key. It becomes the default when no other provider is set up. It answers questions about the page
- Links you open from a tab now nest under it, and new tabs open right below the tab you're on
- Back, forward and reload moved up beside the window buttons
- Liquid Glass throughout the sidebar, History and Downloads, Peek and Ask Nook
- PDF controls to zoom, print, save or open the file in Preview. Cmd+P prints any page, and a page's own print button works now
- Settings > Appearance > Hide border lets the page sit flush against the window (#370)

### Changed

- Peek opens on its own only for links from favorites and pinned tabs to another site. Option-click still peeks any link. On a regular tab, a link that would open a new window opens a new tab
- Peek is a little smaller, with close, split and new tab in one glass group on its left
- Peek and the sign-in window run like a normal tab now, with the full ad blocker, site tweaks, downloads and page dialogs
- Sidebar PiP only picks up a playing landscape video with sound, which keeps Shorts, reels and feed autoplay out. The player's title and progress bars no longer show in the sidebar
- The sidebar has a minimum width so back, forward and reload always fit
- Ask Nook shows its reply as it's written

### Fixed

- Videos on YouTube, Facebook and Instagram flashed black for single frames
- The top of a web page dragged the window, and text there couldn't be selected
- The window buttons now hide with the sidebar and stay hidden after leaving full screen
- Peek could draw the page cut off at the top and left
- Email, phone and other app links did nothing. They open in their app now
- The Settings button in Ask Nook and every Space Settings shortcut and menu item did nothing
- Gemini 3 failed after its first tool call, and GPT-5 and o-series models failed through the OpenAI-compatible provider
- Save Image could send the site's cookies along to wherever the image redirected
- In History, the time filter never refreshed and deleting a row lost your place. History older than 100 days is now cleared in every space; before, only the space Nook opened in was cleared
- In Downloads, Move to Trash opened Finder, and the download indicator could show the wrong download

## 1.1.0

Nook is being revived!

The bundle identifier has changed, so the updater in 1.0.x cannot install the latest version. Download the DMG and replace Nook in Applications to launch it.

The latest release requires macOS 26.

- Reworked and improved tab management
- Spaces and Profiles are simplified and combined now
- Enhanced the built-in adblocking system
- Added custom tweaks for YouTube and Social Media sites
- Improved split view
- PiP is more Arc-like (WIP, tested mainly on YouTube)
- Passkeys work through password managers. iCloud Keychain passkeys are still unavailable for now
- Performed multiple passes to harden security

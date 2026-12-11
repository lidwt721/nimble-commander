# Nimble Commander(lidwt) 2.1.45 — 自用版改造记录

> 📖 文档索引（2026-11-30 精简）：本文件 = 功能清单 + 49 条踩坑；操作流程看 `LIDW_MAINTENANCE_PLAYBOOK.md`；已完成任务的版本/commit 索引看 `LIDW_TASK_ARCHIVE.md`（原 13 份 `LIDW_TASK_*.md` 流水已合并并移入 `.dumate/archive/lidw-tasks-20261130/`）。
>
> 基线：`cfanmaoli/nimble-commander` 2.0（提交 `8bce1c5`）+ TC 风格导航改造；2.1.0 起从 1.9.3c 整体升级到上游 2.0。
> 分支 `lidw-local-2.1`（跟踪 `fork/main`，2.0.x 历史在 `lidw-local`）；签名 `Vorssaint Utils Signing`；bundle id `com.magnumbytes.nimblecommander.lidw`。
> 当前安装：`/Applications/Nimble Commander(lidwt).app`，版本 2.1.45（`CFBundleShortVersionString` = `CFBundleVersion` = 2.1.45）。
> 上游基线：2.1.32 合入 `fd1bab35`（33 提交）；2.1.37 再合入 `f2cfc146`（6 提交）；2.1.41 再合入 `29469fbba`（19 提交）；2.1.42 合入 `a56272c7f`（43 提交，含功能收敛，见功能清单末段）。
> 更新：2026-12-06。
> **版本约定（用户要求）：每次改动都递增一个小版本**（2.0.0 → … → 2.0.6 → 2.1.0 …），改 `Scripts/package_lidw.sh` 顶部的 `VERSION`。

---

## 兼容性要求（自用版，2.1.24 起）

自用版新增或改动的 UI 必须对不同屏幕保持兼容，不再按「某一台机器」写死尺寸：

- **尺寸不写绝对像素**：窗口/面板以「内容理想尺寸」为上限，按 `NSScreen.visibleFrame` 的 85% 收缩；尺寸只能来自内容布局或用户偏好值，不能来自某台显示器的分辨率。
- **跟随窗口所在屏幕**：多显示器、合盖外接、旋转（竖屏）、缩放分辨率都要正确；计算时用 `window.screen`，取不到才回退 `NSScreen.main`，不要默认主屏。
- **只收缩不拉伸**：屏幕变大时不要把窗口拉大（上游设置页是固定布局，拉大只会留白）；只保证小屏不溢出。
- **分栏宽度用拖拽 + 记忆**：侧栏宽 160–400pt、上限为窗口宽度的 40%（2.1.16），默认值只是初值，不按屏幕比例动态变化。
- **自检三种环境**：改任何 UI 尺寸后，至少过一遍 13 寸（1440×900 缩放）、外接 4K、竖屏（1080×1920）；无法实机验证时，代码必须按 `visibleFrame` 计算而不是常量。

## 一、当前生效的功能（最终形态）

| 功能 | 实现位置 | 要点 |
|---|---|---|
| 左侧常驻目录树 | `MainWindowFilePanelState.h/.mm` 的 `LIDWDirectoryTreeNode` / `LIDWDirectoryTreeView` | `NSOutlineView`，从 `/` 懒加载；单击→当前栏，Option-单击→另一栏且不抢焦点，Shift+Option-单击→另一栏新页签；跟随当前目录高亮 |
| 双栏默认多页签 | `Resources/Config.json` 的 `general.showTabs=true` | 用 NC 原生页签，`+` 新增；双击空白新建未生效（事件被 scrollView 吞），代码无害保留 |
| 底部命令行 | `MainWindowFilePanelState.mm` | 路径↵跳转、`!命令`↵送 overlapped terminal、↑↓历史；面板一律从 `m_LastFocusedPanelController` 取 |
| 标题栏常用按钮 | `MainWindowFilePanelsStateToolbarDelegate.mm` | 真 `NSToolbar`：**侧边栏显隐 ▤（第一位，v6.1）** / 后退 ‹ / 前进 › / 上级 ↑ / 新建文件夹 📁+；带 toolbar 配置一次性迁移（`lidw.toolbar.v6.1.migrated`）。Mac 上不需要手动刷新，v6 把刷新换成树显隐 |
| 左侧树显隐（v6） | `MainWindowFilePanelState.mm` + ToolbarDelegate | 点 ▤ 折叠/展开树与分隔线（宽度 230↔0），状态存 `NSUserDefaults lidw.showDirectoryTree`；按钮用显式 target 指向 state（不在响应链上） |
| 窗口高度自由调整 | `MainWindowFilePanelState.mm` 约束 | 树的垂直约束绑到 `m_SplitView.bottom`（不是 superview 底部），splitView 底约束保持 490 |
| Finder 服务菜单不重复 | 打包脚本 | 旧版移出 `/Applications`，名字去掉 `.app`，刷 pbs/Finder |
| 面板视图模式可设置（v7 / 2.0.4） | `PanelViewLayoutSupport.h/.mm` 的 `LIDWDefaultPanelLayout`/`LIDWSetDefaultPanelLayout` + `MainWindowFilePanelState.mm` 的 `applyConfiguredLayoutToPanels` + `ToggleLayout.mm` | 首次运行默认 `layoutIndex=2`（Full list，有竖滚动条）；在「显示 → 视图模式」手动切换到 brief/gallery 后写入 `NSUserDefaults lidw.defaultPanelLayout`，此后重启/新建页签/更新版本都按该设置恢复。key 稳定、bundle id 不变，设置跨版本保留 |
| 工具栏按钮位置可自定义（v7 / 2.0.4） | `MainWindowFilePanelsStateToolbarDelegate.mm` + `AppDelegate.mm` | 利用系统 `NSToolbar allowsUserCustomization/autosavesConfiguration`：「显示 → 自定义工具栏…」（tag 19999）打开原生面板拖拽排序；**迁移 key 冻结为 `lidw.toolbar.v6.1.migrated`，永不 bump**，否则更新会清掉用户排好的顺序 |
| 面板目录/页签恢复（v8 / 2.0.5） | `MainWindowFilePanelState.mm` 的 `decodeRestorableState` + `MainWindowController.mm` 的 `restoreStateWithCoder:` | 修复重启后左右首面板目录被打回家目录 `~/`：①流式列表异步落盘导致 `decodeRestorableState` 误判失败→改看是否真解码了保存的 panels；②macOS 系统窗口恢复的 NSCoder 快照比 NC 自己的 State.json 旧→系统恢复时优先读 State.json。现在左右每个页签的路径、选中页签、焦点侧都完整恢复 |
| 右键"在新标签页中打开"（2.0.6） | `ContextMenu.mm` + `FilePanelsContextMenu.xcstrings` | 右键单个目录时菜单第一项后新增"在新标签页中打开"（中文已本地化）：在**同侧**面板新建页签并导航到该目录，原页签目录不变（Total Commander 式）。仅对单个目录启用 |
| Finder 服务菜单去重（2.0.6） | `Scripts/package_lidw.sh` | xcodebuild 会把 DerivedData 的 `Nimble Commander-Fork.app` 注册进 LaunchServices，其上游 NSServices 导致"Open Folder/Reveal in Nimble Commander-Fork"与 lidwt 重复。打包后把该产物压成 `.zip` 并删除（改名不够——LS 认 `Contents/Info.plist` 不认后缀）；`--no-build` 时从 zip 还原 |
| 自用品牌与版本 | `Scripts/package_lidw.sh` | 打包时改写 Info.plist + zh-Hans `.strings`：名称 `Nimble Commander(lidwt)`、版本随小版本递增、服务菜单名同步。**不改源码**，便于 PR 保持干净 |
| 智能跳转 frecency（2.1.1） | `MainWindowFilePanelState.mm` 的 `showFrecencyJump`，命令行 `>` 触发 | zoxide 式常用目录跳转：复用 NC 原生 `FavoriteLocationsStorage::FrecentlyUsed(30)`（14 天频率+最近度打分，持久化在 State.json `filePanel.favorites.automatic`），列进 `NCCommandPopover`；tag=100 标记跳转项，`onCommandPaletteItemSelected:` 里据路径 `GoToDirWithContext`。第一版只处理 native 路径 |
| 完整操作面板（2.1.2） | `MainWindowFilePanelState.mm` 的 `performKeyEquivalent:` + `showCommandPalette`；`CUI/CommandPopover.mm` | ⌘⇧P 全局唤出（拦截上游的 page setup / dual-single-mode 快捷键，菜单里仍可点）；section 补全 `menu.window.*`（覆盖全部 305 个菜单 action）；`NCCommandPopover` 加 `fuzzyFiltering` 开关（子序列匹配 `gof`→`Go To Folder`），默认 NO 不影响 GoTo 菜单。⚠️ 中文菜单标题的模糊需 CGEvent Unicode 注入，自动化验证受限 |
| 可编辑地址栏 + 复制路径（2.1.3） | `PanelViewHeader.h/.mm` + `PanelView.mm` | 顶部路径栏 `editable=YES`，输入路径↵经 `pathJumpCallback`→PanelController 的 `GoToDirWithContext` 导航（复用 `expandPath:`）；右键「Copy Path」复制当前目录；`setPath:` 在编辑时不覆盖用户输入。⚠️ 分段 breadcrumb 逐级跳转成本较高，留待后续 |
| 工具栏操作面板按钮（2.1.5） | `MainWindowFilePanelsStateToolbarDelegate.mm` + `MainWindowFilePanelState.mm` | 工具栏第 2 位加 ⌘ 按钮（`nc_command_palette`），显式 target 指向 state 的 `onShowCommandPalette:`（面板不在响应链）；点击唤出与 ⌘⇧P 相同的完整操作面板。迁移用**插入式**（新 key `nc.toolbar.command_palette.inserted`，只插不删、永不 bump），保留用户已排顺序和自定义 external tool 按钮。2.1.6 起弹框贴窗口顶部展开（见下） |
| 弹框贴顶定位（2.1.6） | `MainWindowFilePanelState.mm` 的 `showCommandPalette` / `showFrecencyJump` | 弹框顶边贴在锚点底边、向下展开；旧锚点 `NSMidY(self.bounds)+40` 在窗口中部，弹框显得偏低且底部易被截断。改成 `NSMaxY(self.bounds)-1`（内容区顶部/工具栏下方），弹框从窗口顶部下拉、与应用平齐，底部也不再截断 |
| 多列网格弹框（2.1.7） | `CUI/CommandPopover.h/.mm` + `MainWindowFilePanelState.mm` 的两个 show 方法 | 用户嫌长条单列不便：`NCCommandPopover` 加 `columns` 属性（默认 1，不影响 GoTo 菜单等其它调用方）。列数按屏幕宽度/列宽/条目数 clamp 到 1~3；命令面板设 3、frecency 设 2。内部把单 `NSScrollView` 换成 N 个并排表格（列优先切分 `m_RowsPerColumn`），所有数据源/点击/热键走 `(列,行)→扁平索引` 映射（`flatIndexInTableView:forRow:`），复用原单元格渲染。高度取最高列、每列≤30 行；←→ 切列，hover 只留一个高亮。⚠️ 用 `NSView`+显式约束而非 `NSStackView`（后者水平布局垂直默认居中、各列会不齐）；`Base/KeyCodes.h` 无方向键常量，本地定义 Carbon 键码 0x7B/0x7C |
| 右键「重命名」（2.1.8） | `ContextMenu.mm` + `FilePanelsContextMenu.xcstrings` | 补上游缺项：面板右键菜单原本没有重命名（只有「文件 → 原地重命名」和单击已选中文件名的慢点编辑）。新项在「打开方式」之后；仅单选且源 VFS 可写时启用；`OnRename:` 先 `view.curpos` 指向被右键项（**右键不移动光标**），再 defer 一个 main queue 回合调 `startFieldEditorRenaming`（`menuDidClose:` 的 `volatileDataChanged` 会拆掉当场建的编辑框） |
| 标签页右键「发送/复制到另一分栏」「复制标签页」（2.1.9） | `TabContextMenu.mm` + `Actions/TabsManagement.mm` + `Resources/Localizable.xcstrings` | 用户要的是**标签页**上的操作，不是文件上的。标签栏右键在「关闭其它标签页」后加分隔线 + 三项：① **发送到另一个分栏**——把该标签页在另一分栏重建为新标签页，并在本侧关闭原标签页（本侧只剩这一个标签页时无法关，保留原标签页、等同复制）；② **复制到另一个分栏**——只在对侧重建，本侧保留；③ **复制标签页**——在本侧复制一份。重建走 `spawnNewTabInTabView:autoDirectoryLoading:NO` + `copyOptionsFromController:`（取**被右键的**标签页，不是该侧当前标签页）+ `loadListing:`（共享原 listing，压缩包内路径/扁平视图/临时列表原样带过去），最后激活新标签页。上一版误加在文件右键菜单的「发送到另一分栏」已在 2.1.9 撤掉 |
| 侧栏三分区：收藏 / 最近 / 目录（2.1.10） | `MainWindowFilePanelState.mm` 的 `NCDirectoryTreeView` + `Localizable.xcstrings` | 把原本只藏在菜单里的「收藏」`Favorites()` 与「最近」`FrecentlyUsed(20)` 搬进左栏，与原有目录树并列为三区（仍是单个 `NSOutlineView`，区组用 `isGroupItem:` 不可选、11pt 半粗体）。收藏/最近行用 `AnyHolder` 装 `PersistentLocation`，点击/⌥点击/⇧⌥点击沿用树原有语义；跳转走 `AsyncPersistentLocationRestorer`（与 Favorites 菜单同一条路，网络盘/压缩包位置都能去），收藏变化用 `ObserveFavoritesChanges` 刷新，导航时 `revealPath:` 顺带刷新「最近」。右键菜单：目录「添加到收藏」、收藏项「从收藏中移除」、区组「管理收藏…／清除最近记录」，以及「在另一分栏打开」 |
| 命名工作区（2.1.11） | `MainWindowFilePanelState.mm` 的 `filePanel.workspaces` 配置 + 左侧栏「工作区」区 | 把 `encodeRestorableState`（`panels_v1`：两栏每个标签的 `ControllerStateJSONEncoder` 状态；`uiState`：选中标签 + 焦点侧）整体存进配置，另存窗口 frame。侧栏最上方新增「工作区」：点一行即把该布局应用到**当前窗口**——先把两侧标签裁到 1 个再 `decodeRestorableState`（decode 只会往现有标签后面追加，不会替换），最后恢复窗口尺寸；区里还有「＋ 保存工作区…」动作行（弹框命名）、右键「用当前布局更新 / 删除工作区」，保存同名即覆盖。⚠️ 应用工作区会丢弃当前未保存的标签布局 |
| 侧栏行为修正（2.1.13） | `MainWindowFilePanelState.mm` | ① **自动定位不再抢展开状态**：`rebuildSections` 先读四个区的 `isItemExpanded:`、`reloadData` 之后再恢复（只有首次构建才默认展开），`revealPath:` 在「目录」区折叠时直接返回，不再 `expandItem:`；② **收藏区支持拖拽**：`NSOutlineView` 注册 `NSPasteboardTypeFileURL`（面板原生拖拽 `writeObjects:urls` 与 Finder 都用它），`validateDrop:` 只接受落点在收藏区/收藏行且确实含本地目录的拖拽，`acceptDrop:` 用 `ComposeFavoriteLocation` 逐个加入收藏 |
| 修「..」回上级无效（2.1.14） | `Actions/GoToFolder.mm` 的 `GoIntoFolder::Perform` | 上游基线带来的漏 `return`：`item.IsDotDot()` 时先 `GoToEnclosingFolder` 往上跳，但随即又用 `item.Path()` 发了一次 `GoToDirWithContext`——而 `Listing::Path()` 对 `..` 返回的是**当前目录**（去掉尾斜杠），于是往上跳完立刻又跳回来，表现为双击/回车「..」毫无反应。补上 `return;` 后只走上跳这一条路。（单击仍然只是选中——NC 的交互是双击/回车才进入） |
| 修侧栏无法滚动（2.1.15） | `MainWindowFilePanelState.mm` 的 `NCDirectoryTreeView` | 侧栏的 `NSOutlineView` 原来 `translatesAutoresizingMaskIntoConstraints = NO` 又没有任何高度约束，放进 `NSScrollView` 后文档高度恒等于可视高度，展开长树后内容被裁掉且没有滚动范围。改成 frame + `autoresizingMask = NSViewWidthSizable`（`NSTableView` 在 scroll view 里会自己按行数长高），滚动恢复 |
| 侧栏宽度可拖拽 + 记忆（2.1.16） | `MainWindowFilePanelState.mm` 的 `NCSidebarDividerView` + `nc.directoryTreeWidth` | 侧栏宽度原本是写死的 230pt（`kDirectoryTreeWidth`），既不可调也不记忆。分隔线现在兼作拖拽把手：6pt 命中区里画 1pt 发丝线、`resizeLeftRight` 光标，拖动实时改 `m_LeftTreeWidthConstraint.constant`（范围 160–400pt，且上限不超过窗口宽度 40%，窄窗口自动收紧），松手写 `nc.directoryTreeWidth`，双击恢复默认 230；窗口 resize 结束后按当前宽度重新 clamp，不覆盖用户偏好 |
| 修 2.1.16 编译失败（2.1.17） | `MainWindowFilePanelState.mm` 的 `NCSidebarDividerView` | Xcode 的构建参数带 `-Wobjc-missing-property-synthesis -Werror`，四个 block 属性只自动合成了 ivar、没有显式 `@synthesize`，直接报错。补上四个 `@synthesize`（`onDragBegan` / `onDragged` / `onDragEnded` / `onDoubleClicked`）；用 Xcode 的 `*-common-args.resp` 原样复现编译可验证 |
| 记住分区展开状态（2.1.18） | `MainWindowFilePanelState.mm` 的 `NCDirectoryTreeView` + `nc.sidebar.expanded.*` | 之前用 `numberOfRows == 0` 判首次构建、展开状态又从不落盘，重启后四个区全收起。改为每个区（工作区/收藏/最近/目录/Macintosh HD 根）的展开状态存 `NSUserDefaults`，`rebuildSections` 每次按偏好重放（无记录时默认四区展开）；手动展开/折叠由 `outlineViewItemDidExpand:` / `DidCollapse:` 写回，`_rebuilding` 期间不写，避免程序性恢复覆盖用户选择 |
| 记住目录树展开层级（2.1.19） | `MainWindowFilePanelState.mm` 的 `NCDirectoryTreeView` + `nc.sidebar.expanded.folderPaths` | 2.1.18 只记住了分区开关，树内部展开到哪一级重启后全丢。现在把已展开目录的绝对路径收集成数组落盘，`rebuildSections` 展开 `folderRoot` 后按 `pathComponents` 从根逐级 `expandItem:` 恢复（父→子顺序，子节点依赖父节点懒加载）；手动展开/折叠时重新收集写回，`_rebuilding` 期间不写 |
| 折叠目录区仍保留层级记录（2.1.20） | `MainWindowFilePanelState.mm` 的 `NCDirectoryTreeView` | 2.1.19 的收集在目录区折叠时会把 `isItemExpanded:` 读成未展开、把 `folderPaths` 洗掉，恢复又要求目录区展开，于是「折叠目录区 → 重启 → 再展开」后层级丢失。现在折叠时不写路径集合，恢复只要求 `folderRoot` 展开（隐藏项的展开状态由 AppKit 保留），重新展开目录区即回到原层级 |
| 侧栏「最近」数量 + 联动方向设置（2.1.21） | `MainWindowFilePanelState.mm` + `Preferences.mm` | ① 「最近」默认从 20 条降到 **5 条**，偏好 `nc.sidebar.recentLimit`（1–20，越界自动 clamp）；② 去掉「面板导航 → 目录树定位」联动，只保留「目录树 → 面板」；③ 偏好设置新增「侧栏」页（纯代码构建，无 nib、不改 pbxproj）：最近条数下拉 1–20、联动方向「树→面板（默认）/ 双向 / 不联动」（`nc.sidebar.linkMode` 0/1/2）；改完通过 `NSUserDefaultsDidChangeNotification` 立即重建侧栏，不用等下次导航 |
| 修点设置崩溃（2.1.22） | `Preferences.mm` 的 `PreferencesWindowSidebarTab` | 2.1.21 点「设置」直接 SIGTRAP：`PreferencesWindowController.init(controllers:)` 把 ObjC 数组桥接成 `[NSViewController & PreferencesViewControllerProtocol]`，新 tab 没声明该协议，元素成了坏槽位，`controllers.forEach` 读下标即断言崩。补 `#include <NimbleCommanderCommon-Swift.h>` + `@interface ... : NSViewController <PreferencesViewControllerProtocol>`；`toolbarItemImage` 另加非 nil 兜底（Swift 侧为非可选）。编译验证 rc=0 |
| 修侧栏设置页窗口跳变（2.1.23） | `Preferences.mm` 的 `PreferencesWindowSidebarTab.loadView` | `PreferencesWindowController.selectToolbarItem` 每次切页都用 `controller.view.bounds.size` 重设窗口；侧栏页根视图原来是 480×160，点过去整个设置窗口缩水，切回来又变大。改为 730×420，与其它设置页同宽（与「面板」页同尺寸），切换不再跳变 |
| 设置窗口按屏幕自适应（2.1.24） | `PreferencesWindow.swift` 的 `resizeWindowForContentSize` + `fittedContentSize` | 之前窗口尺寸就是页面 view 尺寸（730×420 这类固定值）。现在以页面理想尺寸为上限、窗口所在屏幕 `visibleFrame` 的 85% 为可用上限取 min；多屏/竖屏/缩放分辨率按 `window.screen` 计算，屏幕大时不拉伸（固定布局拉大只会留白），小屏自动收缩。同时把兼容性要求写入文档章节 |
| 修目录树不能收起（2.1.25） | `MainWindowFilePanelState.mm` 的 `storeSectionExpansions` / `onUserDefaultsChanged` | `NSUserDefaultsDidChangeNotification` 是同步发出的：折叠节点时写 `folderPaths` 触发回调，`rebuildSections` 在新值写完前用旧集合把节点重新展开，写回再把「展开」固化，于是每层都「只能展开不能收起」。加静态抑制标志 `g_WritingSidebarDefaults`（写 defaults 期间置位），并让回调只在 `nc.sidebar.recentLimit` 真正变化时重建侧栏 |
| 底部命令行提示精简 + 开关（2.1.26） | `MainWindowFilePanelState.mm` + `Preferences.mm` | 底部那行是 TC 风格命令行 `m_CommandLine` 的 placeholder，原来是一长串英文提示，看着像状态栏。改成一行「输入路径 ↵ 跳转 · ? 命令 · ! 终端 · > 常用」；新增 `nc.commandLine.showHint`（默认开），偏好新增纯代码「界面」页放开关，改完通过 `NSUserDefaultsDidChangeNotification` 即时生效（不重建树） |
| 命令行开关并入「面板 → 行为」（2.1.27） | `PreferencesWindowPanelsTab.xib` + `PreferencesWindowPanelsTab.mm` + `Preferences.mm` | 撤掉 2.1.26 临时加的「界面」整页（含工具栏图标）；开关改名「显示底部命令行」，放到「面板 → 行为」页签最底部。xib 新增 checkbox（target/action 指向 File’s Owner）+ 两条约束，根视图/`tabView`/页签 view 高度 420/372 → 442/394 给新行让位；`loadView` 按 `nc.commandLine.showHint` 种状态（缺省视为开） |
| 列表：智能日期（2.1.28） | `Utility/AdaptiveDateFormatting.{h,mm}` + `List/PanelListViewDateTimeView.mm` | 新增 `FormatSmart`：今天/昨天用系统相对格式（词随 locale 自动变），7 天内「周三 17:24」，更早回落原 `dd/LL/yy HH:mm`；开关 `nc.list.smartDates`（默认开），改动后两栏 `refreshPanel` 立即生效 |
| 列表：大小比例条（2.1.28） | `List/PanelListViewSizeView.{h,mm}` + `List/PanelListView.mm` | 大小列底部 2pt 比例条，按当前列表最大文件归一；`recalculateSizeBarScale` 在 `onDataChanged` 扫一遍且仅在开关打开时扫；目录/未计算/`..` 不画；开关 `nc.list.sizeBars`（默认开），同样进「面板 → 行为」 |
| 侧栏分区拖动排序（2.1.29） | `MainWindowFilePanelState.mm` 的 `NCDirectoryTreeView` | 四个分区（工作区/收藏/最近/目录）可拖动换位，顺序存 `nc.sidebar.order`（token 数组，不是索引）；拖拽走独立 pasteboard 类型 `com.magnumbytes.nc.sidebar.section`，与「拖文件夹进收藏」互不干扰；右键分区还有「上移/下移分区」兜底 |
| README 补自用版说明 + 合并进 fork main（2.1.30） | `README.md` / `README.zh-Hans.md` | 两份 README 各加一节「自用增强 / Self-use additions」，列侧栏分区、命名工作区、命令行与命令面板、标签页菜单、智能日期与比例条、以及修掉的四个毛病；同时把自用线以 `origin/main` 为父重建为「上游 + 功能提交 + 文档提交」，推到 `fork` 的 `main` |
| README 截图换成当前界面（2.1.31） | `Docs/nc.png` | 原图是 1.9 时代界面，换成 2.1.30 实拍：左侧分区侧栏、双栏多标签、智能日期与大小比例条、底部命令行；1512×949 / 510K，比旧图更小 |
| 上游基线对齐 + 版本 2.1.32 | `fork-main-2.1` 链 | 重建链父提交即 `cfanmaoli/main` 最新 `fd1bab35`，上游 33 个提交（Admin Mode 助手迁 SMAppService、RoutedIO 直连 I/O 优先、流式目录加载与视口稳定、审计修复、缩略图缓存、移除 Empty Trash、Help 在线化）随链带入；另对**上游也改过的 10 个文件**做三方合并（7 个自动、3 个手工：`Localizable.xcstrings` 按 key 合并、`GoToFolder.mm` 取上游版本、`PanelViewHeader.mm` 手工合成「可编辑路径栏 + 上游 incomplete 显示」）。20 个 .mm/.cpp 全部 resp 编译通过 |
| README 品牌名改为 Nimble Commander-wl（2.1.33） | `README.md` / `README.zh-Hans.md` | 标题、简介、许可证与版权两行共 8 处由「Nimble Commander-Fork」改为「Nimble Commander-wl」；**app 层面的产品名（pbxproj `PRODUCT_NAME`、`.app` 文件名、偏好设置里 5 条提示文案）本批未动** |
| 全量改名 Nimble Commander-wl（2.1.34） | 53 个文件 / 300 处 + `Bootstrap/AppDelegateCPP.mm` | 把品牌名从「Nimble Commander-Fork」统一为「Nimble Commander-wl」：pbxproj 的 `PRODUCT_NAME` 与 `.app` fileReference、两份 Info.plist（`CFBundleName`/`CFBundleDisplayName`、隐私文案、NSServices 菜单、版权）、`Localizable`/`MainMenu`/`InfoPlist`/`Preferences` 四个 xcstrings、两份 Help 与 Docs、三个 scheme 的 `BuildableName`、`package_lidw.sh`/`build_*.sh`/`appcast.xml`/CI、`Credits.rtf` 与源码注释。**关键坑**：support 目录名来自 `CFBundleExecutable`（`AppDelegate::SupportDirectory()` 用 `NSBundle` 的 `CFBundleExecutable` 拼 `~/Library/Application Support/<exe>`），改名会让现有 Config/State/LanguagePacks 全部"消失"，因此在建目录前加一次性迁移：旧 `Nimble Commander-Fork` 目录存在且新目录不存在时先 `rename`，失败再 `copy(recursive)`。安装名仍是 `Nimble Commander(lidwt).app`（`DISPLAY_NAME` 不变）、bundle id 不变，偏好设置与签名授权不受影响。`WHATS_NEW.md` 与 `LIDW_*.md` 作为历史记录保留旧名 |
| 修 support 目录迁移被抢跑（2.1.35） | `Bootstrap/AppDelegateCPP.mm` | 2.1.34 装到真机后 `~/Library/Application Support/Nimble Commander-wl` 只有空壳（Config/State/LanguagePacks 三个空目录），旧 `Nimble Commander-Fork` 原封不动：`LanguagePack::PacksDirectory()` 与 `SupportDirectory()` 都用 `CFBundleExecutable` 拼路径，语言包先跑并 `create_directories`，于是「目标目录不存在才迁移」的条件不成立（实测 wl 目录 19:13:30 由 LanguagePacks 建出、Config 19:14 才由 AppDelegate 建）。改为用标记文件 `path/.lidw-migrated-from-fork` 判断是否迁过，且目标已存在时先整体改名为 `Nimble Commander-wl.before-migration[-N]` 再迁入旧目录，成功后写标记；rename 失败仍走 copy 兜底 |
| 修工作区恢复后窗口跑出屏幕（2.1.36） | `MainWindowFilePanelState.mm` 的 `applyWorkspaceAtIndex:` | 点侧栏工作区条目后整个窗口“消失”、看着像 app 直接退出：工作区里存的是旧的多屏布局 frame（`{{2434, -231}, {1512, 949}}`），在当前内置 3024×1964 单屏上 `setFrame` 把窗口推到屏幕外（进程其实一直在跑：PID 58896 未变、无崩溃报告、defaults 里窗口位置仍是 `0 0 1512 949`）。恢复时把 frame 收敛到 `self.window.screen.visibleFrame`：宽高先夹到可见区，四条边再依次夹回，最后才 setFrame |
| 再合上游 6 个性能/稳定性提交（2.1.37） | merge commit `eb705dcc5`，基线 `fd1bab351`→`f2cfc146` | 上游新提交全为底层改进、无新功能：`Listing.cpp/+Host.cpp` 流式枚举/合并流水线化、文件名 arena 连续存储 + `string_view`、大目录 FSEvents 缓存、批量 helper/并行 stat、`time_t` 64 位适配、main-queue noexcept 崩溃与流式刷新竞态修复、CI 修正。51 文件 +3187/-638。本地与上游改动文件交集仅 2 个（`PanelListView.mm` 的 2.1.28 比例条 + CI `build.yml`），`git merge-tree` 预演零冲突、三方合并自动完成；`GoToFolder.mm` 的 2.1.14 `..` return 修复经核实仍在（上游本轮也动过该文件，未覆盖）。⚠️ PR #4/#5 已于 11-30 被上游关闭（未合并），维护者明确不接受功能/交互类改动，先开 Issue 探方向、自用版继续迭代 |
| WHATS_NEW 补中文版并补齐 2.1.x（2.1.38） | `WHATS_NEW.md` / `WHATS_NEW.zh-Hans.md` / 两份 README | 英文日志停在 2.0.1、标题还是 `Nimble Commander-Fork`，且没有中文版。新增 `WHATS_NEW.zh-Hans.md`（0.1.0 全史翻译 + 2.1.0~2.1.37 新内容），英文版补 2.1.0~2.1.37 五段（按版本区间分组）并把标题改成 wl；两份 README 的「尚未翻译 / 更新日志」改为指向对应语言版本 |
| 工作区自动记住页签变动（2.1.39） | `MainWindowFilePanelState.mm` / `+TabsSupport.mm` / `.h` | 工作区原来是纯快照：应用后再新增/切换页签不会回写，切走再切回就回滚到保存时的状态。现在 `applyWorkspaceAtIndex:` 记录活动索引，切走前先把当前布局回写到旧工作区；新增/关闭/切换页签、面板路径变化都走 0.7s 防抖的 `scheduleWorkspaceAutosave`，只替换条目里的 `state`、不动 `frame`；用 `encodeRestorableState` 的 JSON 指纹去重，指纹未变不写盘；删除工作区时活动索引失效，保存/更新后活动索引指向该条目 |
| 工作区条目自动配色图标（2.1.40） | `MainWindowFilePanelState.mm` | 侧栏工作区原来共用 `square.grid.2x2`。现在按名字哈希分配 12 个语义 SF Symbol 之一 + 8 个系统色之一，首次缺 `icon` 字段时自动分配并写回 `workspaces[i].icon = {symbol, color}`，之后恒定；同符号冲突顺移一格。彩色用 `NSImageSymbolConfiguration configurationWithPaletteColors`；两个坑：`isTemplate` 只有 getter、`template` 是 C++ 关键字（必须 `[img setTemplate:NO]`），且 `AddMember` 传 int 要先包成 `nc::config::Value` |

### v6（2.0.1 / 2.0.2）— 滚动修复 + 树显隐按钮

- **2.0.1 滚动修复（重要）**：用户反馈"树和文件页签内容超出窗体高度时无法上下滚动"。根因：v4 加树时把 `NSOutlineView` 直接塞进普通 NSView，**没有用 `NSScrollView` 包裹**——树的全部行高变成 intrinsic height，把 `m_SplitView` 撑到 1198px（窗口只有 750px），右侧文件面板跟着一起撑出窗口，滚动区跑到窗口外。修复：树用 `NSScrollView` 包住 documentView，高度不再参与 fitting。验证：`SplitGroup` 1198→679（落回窗口内），滚轮事件前后像素变化确认树和文件列表都能滚 ✅。上游本来 splitView 底约束就是 490，没问题，不要动它。
- **2.0.2 树显隐**：按用户要求把"刷新"按钮换成侧边栏图标 `sidebar.left`，点击折叠/展开左侧树 + 分隔线，状态持久化。踩坑：`MainWindowFilePanelState` **不在文件面板 first-responder 响应链上**（`sendAction:to:nil` 返回 NO），必须给 toolbar item 设**显式 target**（weak 引用，避免循环）。验证：lldb 里 sendAction 返回 YES、defaults 写入 0/1；真实坐标点击后 defaults 1→0；AX 树显示树隐藏时 SplitGroup x 从 327→96、文件面板变宽，AXOutline 消失 ✅。
- 打包脚本改进：旧 `lidw.tmp` 暂存目录移到备份区，不再污染 `git status`。

### v6.1（2.0.3）— 侧边栏按钮置顶 + 文件面板上下滚动

- **侧边栏按钮移到第一位**：`g_LIDWToolbarActions` 数组把 `lidw_refresh`（Toggle Tree）挪到最前。踩坑：`NSToolbar` 有 autosave，光改默认数组对已有用户无效——必须 bump `kMigrated`（`lidw.toolbar.v5.migrated` → `lidw.toolbar.v6.1.migrated`）让它清掉 `NSToolbar Configuration FilePanelsToolbar` 重建。验证：AX 里第一个按钮 `Toggle Tree` x=181，后接 Back/Forward/Up/New Folder ✅。
- **文件面板上下滚动（重要认知）**：用户反馈"右侧文档页签里滚动还是不行"。真相：**不是 bug，是视图模式**——默认 `layoutIndex=1`（Medium/brief 多列）是 `scrollDirection=Horizontal`，只有横滚动条、没有竖滚动条（`AXScrollBar` 只有 H 没有 V），内容超出高度时本来就滚不动。list 视图（`PanelListView`）才有 `hasVerticalScroller=YES`。
  - 踩坑：改 `State.json` 的 `layout:1→2` **完全无效**——NC 走 macOS 窗口恢复（`NSWindowRestoration` / `decodeRestorableState`），面板状态存在系统 NSCoder archive，优先于 State.json；用 Gallery(4) 测试证明 app 根本没读 State.json 的 layout。
  - 修复：在 `MainWindowFilePanelState.mm` 加 `forceListLayoutOnRestoredPanels`，在两个恢复路径（`restoreDefaultPanelOptions` 和 `decodeRestorableState`）末尾把左右所有 panel 的 `layoutIndex=2`；`addNewControllerOnLeftPane:/RightPane:` 里新建页签也设 2。运行时手动切换仍生效，只是下次启动回到 list。
  - 验证：lldb 视图树 `NCPanelBriefView` → `NCPanelListView`；AX 文件面板出现 `AXScrollBar enabled=true`；滚轮后滚动条 value 0→0.675，截图确认左侧 Downloads 滚到中间 ✅。
  - lldb 注意：对 `firstResponder` 直接发 `layoutIndex` 会抛 ObjC 异常把进程搞崩（exit 137），只看视图树字符串即可。

### v7（2.0.4）— 视图模式设置 + 工具栏位置设置（跨更新保留）

- **视图模式设置**：v6.1 是把 `layoutIndex=2` 写死，用户手动切到 brief 后下次启动又回到 list。v7 加 `lidw.defaultPanelLayout` 偏好：缺省=2（list，保证上下滚动），用户在「显示 → 视图模式」里选了别的布局时由 `ToggleLayout::Perform` 写 key；两条恢复路径和新建页签都读这个 key。因为 NSUserDefaults 域跟 bundle id 走、key 不变，所以升级不会丢设置。
- **工具栏位置设置**：原生 `NSToolbar` 已支持右键/菜单自定义拖拽排序并 autosave 到 `NSToolbar Configuration FilePanelsToolbar`。v7 在「显示」菜单加「自定义工具栏…」（tag 19999）作为入口。**关键**：v6.1 那条迁移逻辑会 `removeObjectForKey` 掉 autosave 配置——从此冻结 `lidw.toolbar.v6.1.migrated`，不再 bump，否则每次更新都把用户排好的按钮清空。
- 验证：AX 树按钮顺序 `Toggle Tree, Back, Forward, Up, New Folder, 左侧前往, 右侧前往`；截图确认面板仍是 list + 竖滚动条；新 key 首次运行缺省（list），切换视图模式后才写入 ✅。

### v8（2.0.5）— 修复重启后面板目录/页签不恢复

- 用户反馈：在第一个页签打开 `Downloads`，退出重开后面板回到 `~/`（lidw 层），上次的目录和页签没保住。
- 根因一（误判恢复失败）：cfanmaoli fork 的目录加载改成流式分块，即使 `DirectoryChangeRequest.PerformAsynchronous=false`，真正的 listing 也通过 `dispatch_to_main_queue`（`dispatch_async`）回填。于是 `decodeRestorableState` 末尾用 `data.IsLoaded()` 判断成功时总是 false，`restoreDefaultWindowStateFromConfig` 以为恢复失败，改调 `loadDefaultPanelContent` 把左右首面板导航回 `~/`，正好盖掉刚恢复的路径。修复：用 `did_restore_saved_panels`（确实解码到了 `panels_v1`）作为成功标志，只有完全没有可用保存状态时才回退默认内容。
- 根因二（系统恢复快照更旧）：`restoreStateWithCoder:` 走 macOS `NSWindowRestoration` 时读 NSCoder 快照（只在干净退出时刷新），优先于 NC 自己的 `State.json`，会把旧目录盖回来。修复：`restoreStateWithCoder:` 里先读 `StateConfig()` 的 `filePanel.defaultState`，有值就用它；只有 State.json 为空才回退 NSCoder 快照。
- 验证：把 State.json 左首面板设为 `/Users/lidw/Downloads/`、`selectedLeftTab=0`，`open -a` 冷启动后左侧路径栏显示 `/Users/lidw/Downloads/`、页签名 Downloads、右侧 `lidw/sbin/ai_completion` 三页签都在 ✅；最终无日志版重复同样验证通过。
- 排查心得：判断"恢复到底走哪条路"最快的办法是在 `restoreDefaultWindowStateFromConfig:` / `restoreStateWithCoder:` / `loadDefaultPanelContent` 三处临时 `NSLog` 并直接跑 `Contents/MacOS` 二进制捕获 stderr；`open -a` 才会触发 `NSWindowRestoration`，直接跑二进制不走。调试版跑 `PFMoveToApplicationsFolderIfNecessary` 会把 app 复制一份到 `/Applications/Nimble Commander-Fork.app`，验证完要移走，否则服务菜单重复。

### v9（2.0.6）— 右键新标签页打开 + Finder 服务菜单去重

- **右键"在新标签页中打开"**：用户要在文件夹上右键新开页签显示其内容、原页签目录不动。在 `ContextMenu.mm` 的 `doStuffing` 里"打开"之后加菜单项，`validateMenuItem` 仅当 `m_Items.size()==1 && front().IsDir()` 启用；`OnOpenInNewTab:` 通过 `m_Panel.state` 拿到 `MainWindowFilePanelState`，用 `spawnNewTabInTabView:autoDirectoryLoading:false activateNewPanel:false` 在**同侧**建页签，再构造 `DirectoryChangeRequest`（VFS=item.Host, RequestedDirectory=item.Path）`GoToDirWithContext:` 导航，最后 `ActivatePanelByController:` 激活新页签。中文标题"在新标签页中打开"写进 `FilePanelsContextMenu.xcstrings`，代码用 `NSLocalizedStringFromTable`。
- **关键踩坑**：这里不能直接复用 `RevealInOppositePanelTab`——那是**对侧**面板。同侧要自己用 `isLeftController:/isRightController:` 判断 tabView。
- **Finder 服务菜单又重复**：截图显示"Open Folder in Nimble Commander-Fork / Reveal in Nimble Commander-Fork"与 lidwt 成对出现。根源：xcodebuild 的 `RegisterWithLaunchServices` 把 DerivedData 的 `Nimble Commander-Fork.app`（上游 bundle id + NSServices）注册进 LS，**每次 build 都会重新注册**。修正 `Scripts/package_lidw.sh`：打包后把该产物 `ditto -c -k` 压成 zip 存备份区再 `rm -rf`（`--no-build` 时从 zip 还原）。⚠️ 光改名成 `.archived` 无效——LaunchServices 认 `Contents/Info.plist` 不认文件夹后缀。
- **清理已注册残留**：`pbs -flush` 不够（pbs 从 LS 数据库重读），要先把删除的 app 临时解压回原路径 → `lsregister -u <path>` 注销 → 删除 → 再 `pbs -flush`；最终 pbs 只剩 lidwt 自己的 2 条服务。
- 验证：`BUILD SUCCEEDED`、zip 归档生成、pbs 服务菜单名只剩 `Open Folder/Reveal in Nimble Commander(lidwt)` 各 1 条；bundle 里 `zh-Hans FilePanelsContextMenu.strings` 含 `"Open in New Tab" => "在新标签页中打开"`；截图确认 app 正常运行（树、list 视图、工具栏顺序都在）。⚠️ 交互式右键点菜单在当前安全策略下无法自动化（System Events 权限违例 -10004、swift 脚本被拦），右键功能靠代码审查 + 编译通过确认，需用户手动点一下确认。

已撤回：v1 的 F1–F10 底部按钮栏（用户指出是「照猫画虎」），tag 保留可回看。
NC 原生已有、无需重做：F3 内部查看、F4 外部编辑、批量改名、quick search（含拼音）、收藏/frecency、历史栈与 ⌘[ / ⌘]、鼠标侧键。
最大空白：目录比较 / 同步（本轮未做）。

### 上游同步（2.1.41）

- 合入 `29469fbba`（19 提交，157 文件 / +11105 / −1109）：归档事务化编辑（ZIP 零重压缩改写 + `ArcLARaw` 可写）、21 处上游 bug 修复（VFS / NetFTP / Listing / Tags / VFSIcon）、`Job`/`Operation` 拆解 UAF、`PreferredIOSize` 夹到复制缓冲、VFS host 恢复不再持实例管理器锁、RoutedIO helper 超时 + Admin Mode 移出主线程、终端启动失败明确报错、Sparkle 仅在配置 `SUPublicEDKey` 时启动。
- 窗口恢复改用上游 `WindowRestorationPolicy`（会话标识 + 写入时间，含导入/崩溃两种边界），替换自用版 2.0.5 起「无条件优先 State.json」的临时做法；2.1.39 的每 0.7s 回写让 State.json 更新，正好落在「保存较新则胜出」这条规则里，行为不变而覆盖面更全。
- 冲突 3 处：`MainWindowFilePanelState.mm` 两边都留（上游的 field-editor 守卫排在 ⌘⇧P 面板之前）、`MainWindowController.mm` 采上游策略、`appcast.xml` 保留自用版条目。

### 上游同步 + 功能收敛（2.1.42）

- 合入 `a56272c7f`（43 提交，258 文件 / +44269 / −12231）。上游这一批把我们自研过的能力全部自己实现了一遍，按方案 A 一律用上游实现、删自研重复：
  - **命令面板**：删自研 `showCommandPalette` / `showFrecencyJump` / `m_CommandPalette` / `onCommandPaletteItemSelected` / `commandPopoverDidClose` 与 ⌘⇧P 绑定，改用上游 `CommandPalette` + `ShowCommandPalette` action（⌘P、Esc）。
  - **TC 命令行**：删自研 `m_FKeyBar` / `m_CommandLine` / `onCommandLineSubmit` / `executeCommandLineInTerminal` / 历史上下键 / `kFKeyBarTotalHeight` / `NCCommandLineHintVisible`，改用上游 `PanelCommandLine` + `NCCommandLineBar` + `+CommandLineSupport`；工具栏 palette 按钮的显式 target 与 `onShowCommandPalette` IBAction 一并删除，改走 responder 链。
  - **白得的能力**：目录比较（`Panel/DeepFolderComparison` + `Views/DeepCompareWindowController`）、空格文件夹简报（`FolderBriefInfo`）、Open With 选择器、SFTP 改走系统 OpenSSH（`OpenSSHSession` + askpass）、终端后端迁到 libghostty-vt（`3rd_Party/libghostty-vt` 静态库，CJK 输入法 / truecolor / 鼠标上报）、移除单栏模式并保留自定义分栏比例、简中翻译 +1950 行。
- 保留的自用增强：侧栏四区 + 顺序/宽度/展开记忆、命名工作区 + 图标 + 自动同步、12 套主题、双栏多标签默认、大小比例条、智能日期、改名与 support 目录迁移。
- 冲突 6 处：`SFTPHost.cpp`、`CUI/CommandPopover.mm` 取上游；`ContextMenu.mm` / `.h` 取并集（保留双击新页签 + 上游的在终端执行/在 Finder 显示）；`Localizable.xcstrings` 按 key 三方合并（419 条，仅我方 26 条保留）；`MainWindowFilePanelState.mm` 3 块 — 保留侧栏/分隔线约束，采用上游的 `command_line` 连通约束与 `isCommandLineFocused` 守卫。
- 编译预检：`MainWindowFilePanelState.mm`、`+TabsSupport.mm`、`+OverlappedTerminalSupport.mm`、`+CommandLineSupport.mm`、`MainWindowController.mm`、`MainWindowFilePanelsStateToolbarDelegate.mm`、`ContextMenu.mm` 均 rc=0；plist / pbxproj / xcstrings / appcast 全部合法。已知副作用：`nc.commandLine.showHint` 开关不再作用于上游命令行。

### 系统集成：接管访达打开（2.1.45）

- 设置新增「系统集成」页，开关「接管访达打开」：开启后 `public.folder` 的默认处理程序设为本应用，其他应用的「打开文件夹」直接开 NC-wl；关闭时恢复到开启前记录的处理程序（没有记录则回到 `com.apple.finder`）。
- 实现：`nc::core::FolderHandler`（`Core/LaunchServices.mm`）——`LSCopyDefaultRoleHandlerForContentType` 记录原值、`LSSetDefaultRoleHandlerForContentType(kLSRolesAll)` 设为自身；`applicationDidFinishLaunching` 里 `ApplyStoredPreference()` 重申一次，防止被别的 app 抢走。偏好页沿用 2.1.21 侧栏页的先例，就地实现在 `Preferences.mm`，不动 pbxproj。
- `NimbleCommander-NonMAS-Info.plist` 新增 `CFBundleDocumentTypes: Folder → public.folder`（`LSHandlerRank: Alternate`），这是被 Launch Services 选为处理程序的前提；已有的 `application:openFiles:` → `ServicesHandler::OpenFiles` 对单个目录走 `GoToFolder()`，事件链路无需新代码。
- MAS 版有意不加该声明：沙盒版改不了系统默认程序。

---

## 二、构建与打包

```sh
cd /Users/lidw/workfolw/opensourcecode/nimble-commander-fork
./Scripts/package_lidw.sh --install            # 全量编译 + 自签 + 安装
./Scripts/package_lidw.sh --install --no-build  # 复用二进制：脚本自动从备份区最新 raw-build-*.zip 还原
```

脚本自动完成：bundle id/名称/版本改写、服务菜单改名、删除 `SUFeedURL`、zh-Hans `.strings` 改名、深层自签 + 验签、把旧 app 移出 `/Applications` 为 `.archived` 再安装；打包末尾把 DerivedData 的 raw 产物压成 zip 存备份区并删除，避免 LaunchServices 重复注册服务。
⚠️ `--no-build` 的 zip 是 `--keepParent` 压的，顶层带 `Nimble Commander-Fork.app/` 目录：**必须先解压到临时目录再把内层 bundle 移到 `$APP_RAW`**，不能直接 `ditto -x -k zip "$APP_RAW"`（会嵌套一层、Info.plist 落到子目录导致后面所有 PlistBuddy 写失败）。脚本已按 `$APP_RAW/Contents/Info.plist` 是否存在判断并自愈半还原状态（2.1.4 修）。

本地 tag（可随时切回对比，切完 `git checkout lidw-local` 回主线）：

```
lidw-v1-fkeybar       # 已撤回的 F 键栏
lidw-v2-commandline   # 命令行
lidw-v3-commandpalette# 命令面板（v4 起不再默认暴露，命令行 `?` 仍可用）
lidw-v4-directorytree # 左侧树 + 默认多页签
lidw-v5-toolbar       # 标题栏按钮
lidw-v5.1-resizefix   # 窗口高度修复
lidw-v2.0.0           # 自用品牌 / 版本 2.0.0（仅打包脚本与文档）
lidw-v2.0.1           # 树滚动修复（NSScrollView 包裹）
lidw-v2.0.2           # 树显隐按钮 + 显式 target
lidw-v2.0.3           # 侧边栏按钮置顶 + 文件面板默认列表视图（上下滚动）
lidw-v2.0.4           # 视图模式可设置 + 工具栏位置可自定义（跨版本保留设置）
lidw-v2.0.5           # 修复重启后面板目录/页签不恢复（状态恢复优先级 + 异步加载误判）
lidw-v2.0.6           # 右键新标签页打开 + Finder 服务菜单去重（打包后压缩构建产物）
lidw-v2.1.0           # 整体升级到上游 2.0 (8bce1c5) + 全部 TC 改造；偏好 key 从 lidw.* 中性化为 nc.*（设置重置一次）
lidw-v2.1.1           # > 智能跳转 frecency（复用 FrecentlyUsed）
lidw-v2.1.2           # ⌘⇧P 完整操作面板 + 模糊过滤 + menu.window.*
lidw-v2.1.3           # 可编辑地址栏 + 回车导航 + 右键复制路径
lidw-v2.1.4           # 文档收尾 + --no-build 的 zip 还原嵌套修复
lidw-v2.1.5           # 工具栏新增 ⌘ 操作面板按钮（插入式迁移，保留用户排序）
lidw-v2.1.6           # 命令面板/frecency 弹框改为贴窗口顶部展开
lidw-v2.1.7           # 弹框按屏幕宽度自适应 1~3 列网格（columns 属性，默认单列不影响其它菜单）
2.1.8（未单独提交/tag） # 文件右键菜单补「重命名」；同版的「发送到另一分栏」位置放错，随 2.1.9 一并入库并挪到标签页
lidw-v2.1.9           # 标签页右键新增「发送/复制到另一个分栏」「复制标签页」，撤掉文件右键的错位项
lidw-v2.1.10          # 左栏改成三区：收藏 / 最近 / 目录，含收藏右键管理（参考 SoulSinging）
lidw-v2.1.11          # 命名工作区：侧栏保存 / 切换 / 更新 / 删除窗口布局（参考 SoulSinging）
lidw-v2.1.12          # 修 2.1.11 的真机编译错误（未声明 selector、NSInteger→SizeType 窄化）
lidw-v2.1.13          # 侧栏：目录区折叠时不再自动定位；收藏区支持拖入文件夹
lidw-v2.1.14          # 修「..」（返回上级）双击/回车无效：dotdot 分支漏 return 导致上跳被抵消
lidw-v2.1.15          # 修侧栏展开长目录树后不能滚动（outline 关掉 autoresizing 导致文档高度不增长）
lidw-v2.1.16~2.1.36   # 侧栏宽度可拖拽记忆 / 展开层级持久化 / 联动与设置页 / 改名 Nimble Commander-wl / 工作区窗口越界修复（详见功能表）
lidw-v2.1.37          # 再合上游 6 提交（fd1bab35→f2cfc146），流式加载/arena/FSEvents 缓存等性能稳定性改进，零冲突
lidw-v2.1.38          # WHATS_NEW 中文版 + 英文版补齐 2.1.x（纯文档）
lidw-v2.1.39          # 工作区自动记住页签变动（活动索引 + 防抖回写 + 指纹去重）
lidw-v2.1.40          # 工作区条目自动配色图标（12 符号 × 8 色，首次落盘后恒定）
```

---

## 三、关键踩坑（继续优化前先看这 59 条）

1. `-Werror -Wold-style-cast`：`sender.tag` 用 `static_cast<NSInteger>`，别用 C 风格强转。
2. `itemWithTagHierarchical:` 是 category，必须 `#include <Utility/NSMenu+Hierarchical.h>`。
3. 自定义协议在 `.h` 里被遵循时必须 include 定义，只 `@protocol X;` 会报 "cannot find protocol definition"。
4. ObjC++：`@property` 要显式 `@synthesize`；方法参数别和 ivar 同名（`-Wshadow-ivar`）；C++ 静态数组含 NSString 字面量用 `[[clang::no_destroy]]`。
5. **命令行或树抢走 firstResponder 后 `activePanelController` 是 nil**：一律用 `m_LastFocusedPanelController`；Option-单击路径上绝不能调 `ActivatePanelByController:`。
6. **别往 `FilePanelMainSplitView` 塞第三个子视图**：它把左右面板硬编码为 `subviews[0]/[1]`。新面板做外层 `MainWindowFilePanelState` 的兄弟视图 + 约束。
7. 工具栏按钮要加进 `NSToolbar`（改 ToolbarDelegate），内容区自画条会被系统工具栏盖住；改默认 item 后老配置不显示新按钮。旧做法（v6.1）是一次性 `removeObjectForKey:@"NSToolbar Configuration <id>"` 重建——**2.1.5 起改用插入式迁移**（见坑 16），别再删整份配置，否则用户排好的顺序和自定义按钮全丢。
8. **Auto Layout 高度锁死判定**：contentView 里"钉到 superview 底部"的 required 垂直约束会把 fitting height 钉死；新增子视图的垂直约束要绑到可伸缩兄弟视图。优先级 500（`WindowSizeStayPut`）是分界线：490 可 resize，510/750/Required 全锁死。
9. Finder 服务菜单重复 = 磁盘上多个 `.app` 注册同名 `NSServices`；清理必须把**名字里的 `.app` 去掉**（仅改后缀 `.app.bak` 无效），再 `killall pbs && killall Finder`。`lsregister -kill` 在新 macOS 已移除。
10. 中文环境下只改 `Info.plist` 不够：`zh-Hans.lproj/InfoPlist.strings` 和 `MainMenu.strings` 会覆盖应用名/菜单标题，必须同步改（打包脚本已处理）。
11. 打包脚本别 `rm -rf` 暂存目录（会触发批量删除保护），改成 `mv` 到 `.old-<时间戳>`；给 GUI app 传环境变量要直接跑 `App.app/Contents/MacOS/<binary>`，`open -a` 传不进去。
12. 验证技巧：CGEvent 鼠标点击/拖拽可用，键盘 Unicode 注入被辅助功能权限拦；干净截图用 `screencapture -x -l <windowID>`；测 resize 别让窗口贴屏幕边，否则会误判为锁死。
13. **`NSOutlineView` / `NSTableView` 必须用 `NSScrollView` 包住**（设 documentView），否则它的全部行高会变成 intrinsic height，通过约束把整个窗口 contentView 撑大，表现为"内容超出窗口且无法滚动"。诊断用 AX 树看 `AXWindow` vs `AXSplitGroup` 高度是否匹配；正常时 splitView 应落在窗口内。
14. **toolbar item 的 action 不要默认假设走响应链**：`MainWindowFilePanelState` 在命令行/工具栏抢走 first responder 后不在响应链上（`[NSApp sendAction:to:nil]` 返回 NO）。这类 view 级 action 要给 item 设**显式 weak target**。诊断：`lldb -p <pid>` 里 `po [NSApp sendAction:@selector(...) to:nil from:nil]`，nil 就是没响应者。
15. **升级上游大版本（2.1.0）时的三个坑**：① 上游 2.0 删了 `LetsMove.framework` 和 `PFMoveToApplicationsShim.*`，旧自用分支的这些文件**不能捞回**，否则编译冲突；新基线只用 `git checkout <base> -- Scripts/package_lidw.sh LIDW_IMPROVEMENTS.md LIDW_Screenshots/` 精确捞自用文件。② Xcode 工程变更后默认 DerivedData 目录 hash 可能变，打包脚本必须显式传 `-derivedDataPath "$DERIVED"`。③ build 后 `lsregister` 会占用 raw `.app` 数秒，`rm -rf` 单次常失败；要先 `lsregister -u` 再带退避重试 5 次，否则残留 `.app` 的 `Info.plist` 会继续注册重复服务。④ 中性化后的偏好 key（`nc.*`）与旧 `lidw.*` 不兼容，升级后设置一次性重置。
16. **给已有 autosave 工具栏加新按钮不能删配置**（2.1.5）：NSToolbar 的 `NSToolbar Configuration FilePanelsToolbar` 里 `TB Item Identifiers` 是用户排好的顺序（还可能含自定义 external tool 按钮）。正确做法是**插入式迁移**——用一个全新 key（如 `nc.toolbar.command_palette.inserted`）做一次性检查，往 `TB Item Identifiers` 和 `TB Default Item Identifiers` 里 `insertObject:atIndex:` 新 identifier，其余项原样写回；**这个 key 只插不删、永不 bump**（bump 会触发删除逻辑，跟 `lidw.toolbar.v6.1.migrated` 冻结同理）。⚠️ 验证迁移时必须**先彻底退出旧进程再启动**——`open -a` 对已在运行的 app 只激活、不重跑 `buildToolbar`，会让人误判迁移没生效；`osascript quit` 若被辅助功能权限拦（-10004），用 `pkill -f "Contents/MacOS/Nimble Commander-Fork"`。⚠️ CGEvent 坐标点击工具栏在这台机器上极不稳（窗口位置一变就点空），改用 `lldb -p <pid>` 拿 toolbar item 的 target/action 再 `performSelector:` 触发最可靠。
17. **弹框改多列网格（2.1.7）的几个坑**：① 别用 `NSStackView` 排并排表格——水平布局时它在垂直方向默认居中对齐，内容行数不同的各列高度会不齐、弹框留白；用普通 `NSView` + 显式约束（每列 top/bottom 钉容器、相邻列等宽、首尾贴边）最可控。② 列优先切分后**所有**用行号取 item 的地方（`viewForTableColumn:row:`、`rowViewForRow:`、`heightOfRow:`、`shouldSelectRow:`、`didClickTableRow:`、热键标签）都必须先经 `(table.tag, row) → flat = tag*m_RowsPerColumn + row` 映射，否则点第 2 列会执行第 1 列的命令；数字热键 `itemIndexFromKeyDown:` 返回的本来就是扁平索引，直接 `activateItemAtFlatIndex:` 别再映射一次。③ 过滤后要 `recomputeRowsPerColumn` 并 reload **所有**列（不是只 reload `m_TableView`）。④ `std::min` 混用 `int` 和 `NSInteger` 会因模板推导冲突编译失败（`-Werror`），显式写 `std::min<NSInteger>`。⑤ `Base/KeyCodes.h` 只列历史用到的键，没有左右方向键；本地定义 Carbon 键码 0x7B/0x7C，别引入 HIToolbox。⚠️ 验证过滤态别用英文词测中文菜单（模糊子序列匹配中文字符命中 0 条、弹框缩成空条是正常现象），要用中文词；popover 一失焦就自动关闭，lldb 里对已释放的 window/controller 地址发消息会 EXC_BAD_ACCESS，需在同一批 `expression` 里先重新触发面板再操作。
18. **右键菜单加项（2.1.8）的三个坑**：① 面板右键**不会移动光标**，`panelView:requestsContextMenuForItemNo:` 只按"被点项是否已选中"决定菜单里的条目集合；做重命名这类作用于 cursor 的动作时，必须自己把 `view.curpos` 设到被点项（`data.SortPositionOfEntry`）。② 菜单动作里当场 `startFieldEditorRenaming` 会被随后触发的 `menuDidClose:` → `volatileDataChanged` 拆掉编辑框，要 `dispatch_to_main_queue` 延后一个回合再进入重命名。③ lldb 验证右键菜单：`[NSApp mainWindow]` 在非前台/刚 attach 时常为 nil，改用 `[[NSApp windows] objectAtIndex:0].windowController`；Release + LTO 下 C++ 内联方法（如 `Model::SortedIndexForName`）在表达式里会 "Couldn't look up symbols"，改成用菜单项标题（`CompressHere` 会把文件名写进标题）反查排序位置；`performActionForItemAtIndex:` 可直接触发菜单动作，`expr` 里给消息发送加显式返回类型转换（`(void)NSLog`、`(NSArray *)[menu itemArray]`）才能过编译。
19. **复制/移动标签页要新建标签页而不是让现有面板 `GoToDir`（2.1.9）**：① `spawnNewTabInTabView:` 会把**该侧当前选中面板**的选项复制给新标签页，并挂在该侧已有 listing 上；要复制被右键的那个标签页，必须在创建后补 `copyOptionsFromController:` 再 `loadListing:`。② 用 `loadListing:` 而不是 `GoToDirWithContext:`，压缩包/扁平视图/临时列表才能原样带过去（`loadListing:` 在主线程同步执行）。③ 分栏至少保留一个标签页：本侧只剩一个标签页时不要调 `closeTabForController:`，否则该侧 `leftPanelController/rightPanelController` 变 nil，后续大量代码会拿到空面板。
20. **侧栏三区（2.1.10）的四个坑**：① 只有 `isGroupItem:` 返回 YES 的行才会变成不可选的区组，还要配 `shouldSelectItem:` 挡一道，否则右键/选中会落到组行。② 单元格复用，组行的 11pt 半粗体 + 次要色必须在每次 `viewForTableColumn:` 里重置，不然滚出屏幕再滚回来的普通行会继承组行字体。③ 收藏/最近行不能只存路径字符串——网络盘、压缩包里的位置要靠 `hosts_stack`，用 `AnyHolder` 装 `PersistentLocation`，跳转走 `AsyncPersistentLocationRestorer`，别自己拼 `NativeVFSHostInstance`（那条路只对本地盘成立）。④ `FavoriteLocationsStorage` 由 AppDelegate 持有、创建时机可能晚于侧栏，所以侧栏用「指针比对 + 懒订阅」取它，不要在 `init` 里硬拿。
21. **命名工作区（2.1.11）的三个坑**：① `decodeRestorableState:` 是「往现有窗口里补」而不是「替换」——它会给每侧第二个及以后的标签 `addNewControllerOnLeft/RightPane`，直接调就会在现有标签后追加。应用工作区前必须先把每侧裁到 1 个标签：`removeTabViewItem:` 之外还要手动调 `tabView:didCloseTabViewItem:` 完成 `panelWillBeClosed:` 与控制器数组清理，只删 tab 会留下野控制器。② 存工作区要存整个 `encodeRestorableState`（`panels_v1` + `uiState`），只存目录列表会丢多标签与焦点侧。③ 侧栏工作区行的 `entryIndex` 用配置数组的**原始下标**（跳坏条目时不递增），删除/更新按同一下标操作才不会错位。
22. **构建告警门槛比本地 clang 预检更高（2.1.12）**：Xcode 默认还开着 `-Wundeclared-selector` 和 `-Wshorten-64-to-32`，叠上项目的 `-Werror` 就是硬错误。2.1.11 因此没编过：① `onMainMenuPerformShowFavorites:` 只在 `AppDelegate.mm` 实现、没有任何头文件声明，`@selector(...)` 触发未声明 selector —— 改用 `NSSelectorFromString(@"...")`；② `stored[_index]` 把 `NSInteger` 隐式窄化成 rapidjson 的 `SizeType` —— 必须 `static_cast<rapidjson::SizeType>(_index)`。以后 preflight 命令补上 `-mmacosx-version-min=13.0 -Wshorten-64-to-32 -Wundeclared-selector`，否则这类错误会漏到真机编译。
23. **侧栏的两个易错点（2.1.13）**：① `NSOutlineView reloadData` 之后展开状态会丢，不能在 `rebuildSections` 里无脑 `expandItem:` 所有区（2.1.10 就是这么写的，结果用户折叠「目录」区又被每次导航弹开）——先 `isItemExpanded:` 读、`reloadData` 后再恢复，只有首次构建默认展开；`revealPath:` 在「目录」区折叠时应当**直接返回**，而不是强行展开去高亮。② 侧栏默认完全不接受拖拽，必须 `registerForDraggedTypes:@[NSPasteboardTypeFileURL]`（面板原生拖拽 `writeObjects:urls` 写的就是这个类型，Finder 同理），再实现 `outlineView:validateDrop:proposedItem:proposedChildIndex:` 和 `acceptDrop:`；`validateDrop:` 里要用 `setDropItem:dropChildIndex:NSOutlineViewDropOnItemIndex` 把落点钉到区组，否则 NSOutlineView 会按行插入位置处理。
24. **「..」不能直接复用 `item.Path()`（2.1.14）**：`Listing::Path(ind)` 对 dotdot 条目返回的是 `m_Directories[ind]` 去掉尾斜杠，也就是**当前目录**，不是父目录。`GoIntoFolder::Perform` 里 dotdot 分支原本先 `GoToEnclosingFolder` 再落下去按 `item.Path()` 导航，两次异步跳转互相抵消，双击/回车「..」就没反应。父目录只能通过 `GoToEnclosingFolder`（或 `item.Directory()` 再上一级）拿，拿到 dotdot 分支后必须 `return`。
25. **`NSOutlineView` 放在 `NSScrollView` 里不要关掉 autoresizing（2.1.15）**：`translatesAutoresizingMaskIntoConstraints = NO` 又不给高度约束时，文档视图高度恒等于可视高度——行数再多也撑不出滚动范围，内容被裁掉且滚不动（侧栏展开长目录树时就是这样）。正确做法是保留 frame 布局：`translatesAutoresizingMaskIntoConstraints = YES` + `autoresizingMask = NSViewWidthSizable`，让 `NSTableView` 自己按行数长高；外层 `NSScrollView` 用 Auto Layout 约束即可。
26. **侧栏宽度别按屏幕宽度算，做成拖拽 + 记忆（2.1.16）**：`kDirectoryTreeWidth = 230` 是加侧栏时（`ab5243fed`）写死的常量，既不能拖也不持久化；侧栏是辅助导航，宽度该跟用户习惯和路径深度走，不该跟屏幕尺寸走。分隔线换成 `NCSidebarDividerView`（6pt 命中区、1pt 发丝线），拖动只改 `m_LeftTreeWidthConstraint.constant`，范围 160–400pt 且上限 ≤ 窗口宽度 40%（窄窗口时收紧、最小仍给 160），`mouseUp` 写 `nc.directoryTreeWidth`，双击复原 230。两个易错点：① 拖动 delta 必须用**窗口坐标**并记住起始宽度，用视图坐标会因把手随拖动移动而自加速；② 分隔条宽度从 1pt 变 6pt 后，显隐时的宽度常量要同步改成 `kTreeDividerHitWidth`，否则隐藏时留下 5pt 空白。
27. **Xcode 会把 `-Wobjc-missing-property-synthesis` 当错误（2.1.17）**：`-Werror` 下每个 property（block 属性也算）都必须显式 `@synthesize`，只靠自动合成 ivar 会报 "auto property synthesis is synthesizing property not explicitly synthesized"。本地 clang 预检若没带这个 flag 就漏报——最可靠的做法是直接复用 Xcode 留在 `DerivedData/.../Objects-normal/arm64/*-common-args.resp` 的响应文件：`cd Source/NimbleCommander && clang++ @<resp> -x objective-c++ -c <file>.mm -o /tmp/x.o`，与真机编译等价。
28. **分区展开状态别用「首次构建」推断，要存偏好（2.1.18）**：`first_build = _outline.numberOfRows == 0` 在侧栏改成 frame 布局后不再成立——outline 一旦完成布局就有行数，启动时被判成「非首次」，从 `isItemExpanded:` 读到全 NO，四个区全部收起（用户报的就是这个）。正解是不猜：每个区的展开状态存 `nc.sidebar.expanded.*`（默认四区展开、`folderRoot` 折叠），`rebuildSections` 每次按偏好重放；手动展开/折叠由 `outlineViewItemDidExpand:` / `DidCollapse:` 把五个 `isItemExpanded:` 读回来写偏好，`_rebuilding` 期间抑制写入。注意 SDK **不导出**通知 userInfo 的 item key，别写 `NSOutlineViewItemKey`（本机编译直接报 undeclared identifier），从 outline 读状态更稳。
29. **目录树的「层级」记忆要存路径集合，不是只存分区开关（2.1.19）**：`NSOutlineView` 的展开状态只活在内存里，树又是按需懒加载的，重启时光恢复 `folderRoot` 只会回到 "Macintosh HD" 这一级。做法：把已展开目录的**绝对路径**收集成数组存 `nc.sidebar.expanded.folderPaths`；恢复时从 `_folderRoot` 起按 `pathComponents` 逐级 `loadChildrenForNode:` + `expandItem:`（必须父→子，子节点要父节点加载后才存在）。收集时只遍历 `node.children`（已加载），别为了收集去 stat 磁盘。折叠父节点不会触发子节点的 collapse 通知，所以集合不会被误清空。
30. **折叠目录区不能把层级记录清空（2.1.20）**：2.1.19 的收集逻辑在目录区折叠时会把 `isItemExpanded:` 全读成「未展开」，一写就把上次的 `folderPaths` 抹掉；而恢复又要求目录区已展开，于是「折叠目录区 → 重启 → 再展开」层级就丢了。两个补丁：① 目录区折叠时 `storeSectionExpansions` 直接跳过路径写回（只更新五个区开关）；② `restoreExpandedFolderPaths` 只要求 `folderRoot` 展开即可恢复——AppKit 会保留隐藏项的展开状态，用户重新展开目录区时树已经在原层级。
31. **自用设置项别急着改 pbxproj（2.1.21）**：给偏好设置加一页时，新建 `PreferencesWindowXxxTab.{h,mm}` 还得手工改 `project.pbxproj`（PBXBuildFile / PBXFileReference / Sources 阶段），一处写错整个工程都编不过。更省的做法是把纯代码的 `PreferencesWindowSidebarTab` 直接写进 `Preferences.mm`（该文件已在 target 里），在 `CreatePrefWindow` 的 tabs 数组里 `[PreferencesWindowSidebarTab new]` 即可——只需实现 `identifier` / `toolbarItemImage` / `toolbarItemLabel` 三个方法，视图用 `loadView` 代码搭（`NSGridView` + `NSPopUpButton`）。协议 `PreferencesViewControllerProtocol` 来自 Swift 生成头，ObjC 侧不显式声明该协议也能跑，靠 respondsToSelector。设置值走 `NSUserDefaults` + `NSUserDefaultsDidChangeNotification` 即可即时生效。
32. **ObjC 类塞进 Swift 协议数组必须显式声明协议（2.1.22）**：`PreferencesWindowController.init(controllers:)` 的形参是 `[NSViewController & PreferencesViewControllerProtocol]`，ObjC 的 `tabs` 数组桥接成 Swift 存在类型数组时，**元素不满足协议不会报错，而是留下一个坏槽位**，`controllers.forEach` 一读就 `_ArrayBuffer._getElementSlowPath` 断言崩（EXC_BREAKPOINT，从栈上看不出原因，只能靠符号定位到 `PreferencesWindow.swift:38`）。修法：`@interface PreferencesWindowSidebarTab : NSViewController <PreferencesViewControllerProtocol>` 并 `#include <NimbleCommanderCommon-Swift.h>`（其它 tab 的 .h 都这么干）。另一个隐患：协议里 `toolbarItemImage` 在 Swift 是非可选 `NSImage`，ObjC 返回 nil 也会崩，必须兜底成 `[[NSImage alloc] init]`。这类问题编译期看不出来，只能靠声明正确或运行验证。
33. **设置页根视图尺寸就是窗口尺寸（2.1.23）**：`PreferencesWindowController.selectToolbarItem` 每次切页都用 `controller.view.bounds.size` 调 `resizeWindowForContentSize`，所以新增 tab 的 root frame 宽度必须与同组一致（本项目都是 730pt；高度 140–420 各不相同，切页本来就有轻微高度变化）。我们的侧栏页最初 480×160，点过去整个设置窗口直接缩水。改成 730×420 后与「面板」页完全同尺寸，切换无跳变。
34. **设置窗口尺寸别写死，按屏幕算（2.1.24）**：`NSScreen.main` 不等于「窗口所在屏幕」，多屏或合盖外接时要先取 `window.screen` 再回退 `NSScreen.main`；`visibleFrame` 已经扣掉菜单栏和 Dock。窗口尺寸取 `min(页面理想尺寸, visibleFrame * 0.85)`，不要先写死再「适配」——上游各设置页 xib 是固定 730 宽布局，拉大只会留白，所以只收缩不放大。Swift 侧只能 typecheck 验证：`swiftc -typecheck -module-cache-path /tmp/swift-module-cache`（沙箱默认模块缓存不可写，会报 `Operation not permitted`）。
35. **写 NSUserDefaults 会同步回调，别在里面重建 UI（2.1.25）**：`storeSectionExpansions` 每次展开/折叠都写 5 个 bool + 一个路径数组；`NSUserDefaultsDidChangeNotification` 是**同步**发出的，`onUserDefaultsChanged` 立刻重入 `rebuildSections`——此时新的 `folderPaths` 还没写完，rebuild 按旧集合把刚折叠的节点重新展开，随后写回又把「展开」固化，表现就是「只能展开、不能收起」。修法：写 defaults 期间置静态标志 `g_WritingSidebarDefaults`，回调先检查它；且 `onUserDefaultsChanged` 只在 `nc.sidebar.recentLimit` 真的变化时才重建，别对所有 defaults 变更都重建侧栏。
36. **placeholder 也算 UI，别把它当状态栏（2.1.26）**：底部 `m_CommandLine` 的 `placeholderString` 原来是一整句 `path↵go · !cmd↵run in terminal · ?↵commands · >↵frequent · ↑↓history`，长到像状态条，用户以为没用。占位提示只该是一行短句且可关闭；用 `nc.commandLine.showHint` + `onUserDefaultsChanged` 里的 `updateCommandLinePlaceholder` 即时生效。注意该调用要放在 `g_WritingSidebarDefaults` 检查之后、`recentLimit` 变化判断之前——改开关不需要重建侧栏。
37. **设置项别急着开新页，先归到语义所属的页签（2.1.27）**：2.1.26 为一行提示开关新开了「界面」整页 + 工具栏图标，第二天就被要求撤掉——自用版的设置项要贴着语义归属走（底部命令行属于「面板 → 行为」）。往别人写好的 xib 页签里加一行有几个固定套路：① 这类页是 top-anchored 约束链（`ZdQ-lR-XN2.top = view.top + 20` 往下串），底部没有余量，加行必须把根视图 / `tabView` / 页签 view 的高度一起 +22，否则新控件落到 view 外；② xib 里 `firstItem.top secondItem.bottom constant="6"` 表示「first 在 second 下方 6pt」（Xcode 存的是翻转常量），照抄相邻行即可，别按 AppKit 的 y-up 符号反推；③ checkbox 用 target/action 指向 File’s Owner（`target="-2"`），不要用 `NSUserDefaultsController` 的 `values.*` 绑定——key 不存在时绑定读成 nil、复选框显示未勾选，而我们的语义是「缺省=开」；④ 改完必须 `xcrun --sdk macosx ibtool --compile /tmp/x.nib x.xib` 过一遍，nib 的 XML 错误只有它能查出来（clang 编译完全不碰 xib）。

---

38. **「看起来缺的功能」先 grep 一遍（2.1.28）**：以为「列标题右键选列」没有，实际 `PanelListViewTableHeaderView.menu` 早就返回 `NCPanelListView.columnsSelectionMenu`（nib 在 `Panel/List/Base.lproj/PanelListViewColumnsMenu.xib`，7 项 + `onToggleColumnVisibilty:`，勾选态靠 `validateMenuItem:`），白翻了一遍代码。这个仓库的老功能很全，动手前先搜实现。
39. **智能日期别只依赖 CFDateFormatter 的相对开关（2.1.28）**：`kCFDateFormatterDoesRelativeDateFormattingKey` 只处理今天/昨天/明天这类词，一周内的「周三」得自己用 `dateFormatFromTemplate:@"EEE"` 拼；另外列表日期是画进 CTLine 的，开关改了要等行重填才变，所以开关变化时直接 `refreshPanel` 两栏（会重新枚举目录，但只在点开关时发生）。大小比例条的缩放基准是「当前列表最大普通文件」，只在开关打开时扫一遍，别放进 `fillRowView` 那种热路径。

40. **分区顺序要存 token，不能存索引（2.1.29）**：`_root.children` 是四个分区节点，顺序一眼看是「数组下标」，但索引会随将来增删分区而错位，所以 `nc.sidebar.order` 存的是 `workspaces/favorites/recent/folders` 这样的 token 数组，读取时再映射回节点、缺失的补到末尾。两个易错点：① 分区拖拽必须用独立 pasteboard 类型，否则会和已有的「拖文件夹进收藏」抢 `NSPasteboardTypeFileURL`，收藏区会把分区头当文件夹吞掉；② `acceptDrop` 里「先移除源再插入」时，若源在目标之前，插入点要 `-1`，否则右移一格；写默认值前还记得复用 `g_WritingSidebarDefaults` 抑制重建回环（2.1.25 的老坑）。

41. **本地老历史与上游没有共同祖先，别再试图直接 merge（2.1.32）**：本地 `lidw-local-2.1` 的 `17f7f1ed8` 是一个「base: sync」快照提交，和 `cfanmaoli/main` 不是同一条历史，直接 `git merge origin/main` 只能靠 `--allow-unrelated-histories`，等于全树冲突。正确做法是重建链：`git read-tree origin/main` + 按路径叠加自用改动 + `git commit-tree -p origin/main`，这样链天生就在上游之上，`git merge origin/main` 自然报 `Already up to date`。重建链建好后要把工作分支也切过去，否则「代码已同步、本地分支却没有」会一直对不上账。

42. **重建链「按路径叠加」会悄悄盖掉上游改动（2.1.32）**：重建链当初是「`read-tree origin/main` + 按 `git diff 自用base..自用tip` 的路径叠加」，但自用 base 本身是个旧快照，`PanelView.mm` 这类「既有上游新改动、又出现在自用 diff 里」的文件会被整份覆盖成旧版——编译时报 `-Wincomplete-implementation: viewportScrollPosition not found` 才发现。正解是对「上游改过 ∩ 自用改过」的文件做**三方合并**（base=自用 base、ours=自用 tip、theirs=上游最新）：`git merge-file -p ours base theirs`，`Localizable.xcstrings` 这种 JSON 要按 key 合并，别直接跑文本合并。

43. **上游把无参方法改成带参时，自用调用点不会自己跟（2.1.41）**：`8d01f7316` 把 `-activateOverlappedTerminal` 改成 `-activateOverlappedTerminal:(bool)_report_error`，上游自己的调用点都改了，但自用版 `executeCommandLineInTerminal:` 里那处 `!命令` 交接调用没人动；`git merge` 不报冲突（不同文件），`xcodebuild -list`、`plutil`、`xmllint` 也全绿，只有真正 `clang` 编到那个 `.mm` 才报 `no visible @interface ... declares the selector`。教训：合并后必须对「上游改过 ∩ 自用改过」的每个 `.mm`/`.cpp` 各跑一次 `clang++ @<resp> -x objective-c++ -c`，不能拿「合并无冲突」当编译通过。参数取 `false` 与旧 void 版一致（命令行交接静默失败）。

44. **同一个 bug 上游有更完整方案时，别两套并存（2.1.41）**：自用版 2.0.5 起为「重启回到旧标签页」打的补丁是「系统恢复时无条件优先 `State.json`」，上游 `ea782802b` 则用 `WindowRestorationPolicy` 按会话标识与写入时间判断，还额外处理了「导入设置后系统副本被替换」「崩溃后系统副本更新」两种边界。两套语义重叠、同时存在必然互相打架（谁先读谁生效），所以 2.1.41 撤掉自用补丁、整段改用上游实现。判断依据不是「谁代码新」，而是我们的 `filePanel.defaultState` 写入更频繁（2.1.39 每 0.7s），更贴合「保存较新则胜出」这条规则。撤换前要确认上游策略的准入条件（本例是 `g_ConfigRestoreLastWindowState` 与「仅本次启动的第一个窗口」）不会把我们的工作区自动保存挡在外面。

45. **上游把同一能力自己做出来后，删自研而不是并存（2.1.42）**：43 提交里上游补齐了命令面板、TC 命令行、对面板终端、目录比较，与我们 2.1.x 的自研实现逐个撞车。并存的代价不是多几行代码，而是两套 ivar / 快捷键 / 首响应者争夺（⌘⇧P 与 ⌘P、两个底部条、两套检测第一次响应者的守卫）。做法：功能类冲突一律取上游，删掉自研方法的**同时**清掉它的 ivar、常量、IBAction、工具栏显式 target 和 delegate 回调，否则 `-Werror` 下立刻报未声明 selector；删完必须逐个真编译，`git merge` 零冲突 + JSON/XML 校验全绿都发现不了这类错误（本轮 `updateCommandLinePlaceholder` 就是这样残留的）。

46. **预编译头路径不会跟着 merge 更新（2.1.42）**：上游把终端后端换成 libghostty-vt，新增 `3rd_Party/libghostty-vt/include/ghostty/vt.h`，`Term/Terminal.h` 直接 include 它。沙箱里沿用旧的 `*-common-args.resp` 预检会报 `'ghostty/vt.h' file not found` —— 这不是代码错，而是 resp 里还没有新的 header search path。补 `-I<repo>/3rd_Party/libghostty-vt/include` 即可；正式构建由 Xcode 的 pbxproj（已自动合并）提供该路径。

47. **`.xcstrings` 三方合并必须把 null 当"不存在"（2.1.43）**：按 key 合并 `Localizable.xcstrings` 时，只要一侧删了某个键，逐层递归就会把另一侧缺失的值写成 `"key": null`。产物 `json.load` 完全合法、`plutil`/`xmllint` 也不报，但 Xcode 的本地化编译步骤直接报 `error: Missing required value for key '…' inside 'strings'`、整包 BUILD FAILED（2.1.42 就是这样翻车的）。正确做法：合并函数里 `o is None and t is None → None`、`o is None → t`、`t is None → o`，最后把值为 `null` 或非字典的键 prune 掉。校验必须跑编译器本体：`xcstringstool compile <file> --output-directory /tmp/x`，`rc=0` 才算过。

48. **删了实现，别留下悬空的 `@property`（2.1.44）**：2.1.42 收敛时删掉自研命令面板的全部实现并整份取上游 `CommandPopover.mm`，但 `CUI/include/CUI/CommandPopover.h` 里我们加的两个属性 `fuzzyFiltering`、`columns` 还留着，上游实现里没有它们 → `-Wobjc-missing-property-synthesis`。`common.xcconfig:71` 的 `OTHER_CPLUSPLUSFLAGS` 带全局 `-Werror`，于是 CUI 目标编译直接 BUILD FAILED（日志里只有这 2 条 error）。教训：收敛功能时「方法 + ivar + 属性 + 常量」要一起清；而且**预检必须按 target 加 `-Werror`**——我之前习惯性带 `-Wno-deprecated-declarations` 且不加 `-Werror`，正好把这类问题全遮住。现在扫描命令：`clang++ @<target 的 resp> -Werror -Wobjc-missing-property-synthesis -Wobjc-interface-ivars -x objective-c++ -c <file>`。

49. **用 edit 改 .h 时别把 `private:` 成员块抄进 newString（2.1.45）**：给 `LaunchServices.h` 加新类时，oldString 取了「方法声明 + `private:`」，newString 里又把 5 个成员和 `};` 写了一遍，结果旧成员块残留在文件后半段，编译报 `LaunchServices.h:67: extraneous closing brace`。附带：预检命令里手写不存在的 `-Wobjc-interface-vars`（真名 `-Wobjc-interface-ivars`）在 `-Werror` 下会先报 unknown warning option，整次编译失败，看着像代码错但其实是指令写错。

50. **改完 `CFBundleDocumentTypes`，Launch Services 不会自动重认（2.1.46）**：2.1.44 的包没有 `CFBundleDocumentTypes`，2.1.45 才加上 `Folder → public.folder`，但 LS 的记录按 bundle 路径缓存，同一路径换新包后仍留旧记录——`lsregister -dump` 里能看到 `claimed UTIs: public.folder`，`public.folder` 的候选处理程序里却没有我们，于是 `LSSetDefaultRoleHandlerForContentType(kLSRolesAll)` 一直返回 `-10814 kLSNotAnApplicationErr`。修法：set 之前先 `LSRegisterURL(bundleURL, true)` 强制刷新自身记录。第二个坑同源：`Enable()` 原来「先写 `previous` 再 Set」，Set 失败就直接 return，NSUserDefaults 里留下 `previous = com.apple.finder` 而 `handleFolders` 从未写入，UI 只会 `NSBeep()` 回弹，看起来就是「开关点了没反应、一直灰着」。现在一律「Set 成功之后才写 previous / enabled」，失败把 `OSStatus` 交给设置页弹窗显示，并在 `IsEnabled()==NO` 时顺手清掉 2.1.45 留下的脏 `previous`。排查这类问题看两处：`defaults read <bundleid>` 有没有目标键、`defaults read com.apple.LaunchServices/com.apple.launchservices.secure LSHandlers` 有没有对应 UTI 条目。

51. **`loadViewIfNeeded` 是 macOS 14+，预检参数也常被漏掉（2.1.47）**：`-[NSViewController loadViewIfNeeded]` 在 iOS 9.0 就有，在 macOS 直到 14.0 才加；本工程部署目标 13.0，又全局开着 `-Wunguarded-availability-new` + `-Werror`，写上去直接编不过（`'loadViewIfNeeded' is only available on macOS 14.0 or newer`）。想强制加载视图用 `(void)self.view;` 就够——没加载时 `-loadView` 本来就会把状态设对。更隐蔽的坑是**预检参数不全**：`*-common-args.resp` 只有 target 公共参数，`-Wunguarded-availability-new`、`-target arm64-apple-macos13.0` 这类得自己补，否则本地 `clang++ @resp` 全绿、真机 `xcodebuild` 报红。预检命令记得补这两个参数，并且**不要用管道拿 rc**（`cmd | head` 的 `$?` 是 head 的）：`cmd > log 2>&1; rc=$?` 再 `grep ' error:' log`。

52. **`LSSetDefaultRoleHandlerForContentType` 在当前 macOS 上恒返回 -50（2.1.48）**：用 ctypes 把 `LSCopyDefaultRoleHandlerForContentType` 拿到的 handler（`com.apple.finder`）原样喂回 set，四种 role mask（`kLSRolesAll` / `Viewer` / `Editor` / `Shell`）**全部**返回 `-50 paramErr`——不是参数写错，是这套 CoreServices 旧 API 的写路径已被系统拒用（读还能用）。别在它上面继续试错，换 `NSWorkspace`：`-setDefaultApplicationAtURL:toOpenContentType:completionHandler:`（macOS 12+，异步）设、`-URLForApplicationToOpenContentType:`（同步）读，`UTType` 用 `[UTType typeWithIdentifier:@"public.folder"]`；异步接口要自己轮询结果，轮询只能放后台队列，否则主线程等待会和主队列回调互锁。顺带两个小坑：① `lsregister` 不在 `PATH`，完整路径是 `/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister`，给用户的提示里别写裸命令（2.1.46/47 就写了，用户照抄报 command not found）；② `-[NSViewController loadViewIfNeeded]` 是 macOS 14+，部署目标 13.0 用 `(void)self.view` 代替（见坑 51）。

53. **`kLSNotAnApplicationErr` 是 -10811，别把它当成系统错误展示（2.1.49）**：2.1.48 为了保住同步接口，把 `NSWorkspace` 的异步设置包成「发起 + 轮询 3 秒」，失败时返回 `kLSNotAnApplicationErr`，于是弹窗写着「系统返回错误 -10811」——其实系统什么都没说，是我们自己超时（查 `LaunchServices/LSConstants.h`：`kLSNotAnApplicationErr = -10811`、`kLSApplicationNotFoundErr = -10814`）。`setDefaultApplicationAtURL:toOpenContentType:completionHandler:` 的失败原因**只在** completion 的 `NSError` 里（`domain`/`code`/`localizedDescription`），任何同步包装都会丢信息：要么让 UI 直接接 completion handler，要么就别报错误码。另外「completion 给 nil 但当前处理程序没变」是另一种状态（系统收下请求但没落地），要单独提示并点名还在占位的 app。

54. **工作区里存窗口 frame 是语义错误（2.1.50）**：`filePanel.workspaces` 每项原本是「窗口布局快照」——`{name, frame, state}`，于是 `-applyWorkspaceAtIndex:` 末尾会 `setFrame:` 把窗口搬回保存时的位置，副作用是「点一下侧栏条目，整个 app 像自己动了一下」。2.1.36 的修补只是把 frame 夹进 `visibleFrame`（解决换显示器后窗口不可见），没触及「恢复状态该不该动窗口几何」这个根本问题。结论：切换视图状态 ≠ 改变窗口位置/尺寸，除非用户明确期待后者；现在保存不写 `frame`、恢复不读 `frame`，老条目里的字段留着但无效。

55. **「当前是哪个工作区」得先持久化，才有东西可画选中态（2.1.51）**：`m_ActiveWorkspaceIndex` 原先只活在内存里（init 直接写 -1），冷启动后系统根本不知道当前布局属于哪个工作区，所以侧栏只能让所有条目长得一模一样。补配置键 `filePanel.activeWorkspaceIndex`，在 apply / save / delete 三处同步，再给 `NCDirectoryTreeView` 加 `activeWorkspaceIndex` 属性，setter 里**只重做图标**：`.fill` 变体 + `[config configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:14 weight:NSFontWeightBold]]`，别为了换图标去 `rebuildSections`——整树重建会让展开态和滚动位置抖一下。符号本身可能没有 `.fill` 变体，取不到就回退原符号。2.1.52 起选中条目的颜色不再用调色板色，而用 `NSColor.labelColor`——浅色外观下就是黑色、深色外观下自动反白，实心 + 加粗 + 黑三者一起才够显眼；不要直接写 `NSColor.blackColor`，深色外观下会黑成一团看不见。

56. **工作区右键菜单少了「重命名」，只能靠另存+删除绕（2.1.53）**：`menuNeedsUpdate:` 里 `NCSidebarNodeKindWorkspace` 分支原先只有 Update/Delete；重命名要新增三个入口——菜单项「Rename Workspace…」、tree 侧 `-onRenameWorkspaceFromSidebar:`、delegate `-directoryTreeDidRequestRenameWorkspaceAtIndex:`，最后落到 `-commitWorkspaceRenameAtIndex:toName:` 改配置。两个要点：① 改名**只动 `name` 字段**，rapidjson 必须 `RemoveMember("name")` 再 `AddMember`（直接 AddMember 会因同名成员 assert），`state`/`icon` 自然保留；② 改完只需 `rebuildSections`，图标由 `icon` 字段决定、不会因名字变化重新哈希。新增英文 key 要同步进 `Resources/Localizable.xcstrings`，用 `json.dumps(indent=2)` 原样写回（**不要**顺手把 `"key": ` 改写成 `"key" : `，那会造成 3300 行噪声 diff），再用 `xcrun xcstringstool compile` 校验。

57. **列表里加「展开三角」要先认清「行号即索引」（2.1.55）**：`NCPanelListView` 的 `numberOfRowsInTableView` 返回 `m_Data->SortedEntriesCount()`，`cursorPosition` 就是 `selectedRow`，选择/拖放/右键/排序全按行号走，而 `PanelData` 没有父子概念。所以「点箭头就地插子行展开」不是加个控件，要引入显示行映射层并逐处改造。2.1.55 只做了低风险那一半：`PanelListViewGeometry` 加 14pt 的 `DisclosureWidth()` 槽位（`FilenameOffsetInColumn()` 必须同步加上，否则图标与列头错位）、`PanelListViewNameView` 在槽里画三角并实现 `disclosureHitTest:`、`PanelListViewTableView` 在**已有** `mouseDown:` 里先判命中（它本来就把点击转给 `panelView`，另加一个同名方法会 `duplicate declaration`）、点中后走通知让 `NCDirectoryTreeView` 先 `expandItem:_foldersSection` 再 `revealPath:`。取路径用 `item.Path()`（不是 `HostPath()`），`NSString stringWithUTF8StdString:` 记得 `#include <Utility/StringExtras.h>`。

58. **工作区排序要同时搬「活动标记」（2.1.56）**：`filePanel.workspaces` 是数组，条目互换位置时 `filePanel.activeWorkspaceIndex` 存的是**下标**，必须跟着换（`_index` 与 `target` 两个方向都要判断），否则黑色实心标记会停在旧槽位、指到别人的工作区。菜单项可用性用 `node.entryIndex` 判断边界（`>0` / `<count-1`），`count` 从 `GlobalConfig().Get(g_ConfigWorkspaces).Size()` 取一次即可，别在回调里再查不同作用域的变量。实现上不必建指针数组再 `std::swap`：重建数组时按 `i == _index ? target : (i == target ? _index : i)` 取源下标，一处循环就够。

59. **自绘行别用「缓存标志」控制子控件（2.1.57）**：列表行视图是复用的，`setItem:` 只在条目**变化**时才执行；首屏新建的行走的是 `initWithItem:`，根本不经过那段，所以「在 `setItem:` 里设 `nameView.disclosure`」必然表现为「有的行有、有的行没有」。凡是能从 `row_view.item` 直接推出来的外观（是否目录、是否符号链接），就在 `drawRect:` 与命中测试里现场判断，不要存状态。另一个观感点：填充三角看着像个色块，用 `lineWidth 1` + 圆角端点的描边 chevron 才接近系统 disclosure。

60. **「点箭头等于双击」是命中判定静默失败（2.1.58）**：2.1.57 的 `mouseDown:` 依次用 `columnAtPoint:` 取列索引、`objc_cast` 成 `PanelListViewNameView`、两次 `convertPoint:`；任一环节不合就判定失败，而失败路径就是 `[self.panelView panelItem:-1 mouseDown:event]`，所以用户看到的是「点箭头和双击一个样」，甚至直接进了文件夹。改法：`rowAtPoint:` → 固定取 `viewAtColumn:0`（`PanelListViewRowView.nameView` 用的就是这个索引）→ 在表格坐标系里算 `point.x - NSMinX([self rectOfRow:row]) - NSMinX(column_view.frame)` 量 21pt 槽位 → 用 `rowViewAtRow:` 的 `item.IsDir()` 确认是目录。教训：凡是「命中就 `return`、否则转发给下层」的写法，失败是完全无声的，判据不能依赖列索引、类型转换这类中间态，要能直接落到几何量上；也正因为静默，第一版才误以为链路接好了。补丁（2.1.59）：列是允许重排的（`PanelListView.mm` 里 `allowsColumnReordering = true`），所以别用 `viewAtColumn:0` 硬定位名称列——遍历列找 `PanelListViewNameView`，再按它的 `frame` 量槽位，否则用户把「大小」「修改日期」拖到左边后，点箭头会落到错误的列上。**真正的原因（2.1.60）**：`PanelListViewTableView` 的 `-mouseDown:` 压根收不到文件名单元格的点击——hitTest 命中的是 `PanelListViewNameView`，它 `[super mouseDown:]` 抛给 `PanelListViewRowView`（`List/PanelListViewRowView.mm:416`），row view 又直接调 `[self.listView.panelView panelItem:my_index mouseDown:event]`。2.1.57/2.1.58/2.1.59 三版都改在这个不会被调用的方法里，`-disclosureHitTest:` 因此一直是死代码。教训：**动事件处理前先用 hitTest / responder chain 确认谁真正收到事件**，别看到「表格的 mouseDown」就当成入口——view-based table 的 cell view 会把点击抢走。

## 四、状态与待办

- 2026-11-26 已清理 22 份旧归档（约 528 MB）到废纸篓，磁盘上只剩一份自用版；源码与 tag 都还在，随时可重新编译回滚。
- 2026-11-27 已向上游发 PR #4（https://github.com/cfanmaoli/nimble-commander/pull/4），单提交 `6d4555b`（13 文件 +890/-20，可与上游 2.0 干净合并）；未动远程 tag / Actions / appcast。
- 2026-11-27 自用版整体升级到上游 2.0 并发布 2.1.0（分支 `lidw-local-2.1`）。上游 2.0 带来：目录枚举可中断（百万条目时导航不再卡死）、QuickLook 缩略图全异步、移除 LetsMove、SHA-256 校验、最低 macOS 13。**偏好 key 从 `lidw.*` 改为 `nc.*`，旧设置一次性重置**（树显隐/视图/工具栏顺序回到默认）。
- 2026-11-28 README 补自用版说明；自用线重建后合并进 `fork/main`（2.1.30）。
- 2026-11-28 侧栏分区可拖动排序（2.1.29），顺序持久化到 `nc.sidebar.order`。
- 2026-11-28 列表三项打磨：智能日期、大小比例条已完成（2.1.28），列标题右键选列经核实本来就有。
- 2026-11-28 2.1.26 的「界面」整页撤掉，命令行提示开关并入「面板 → 行为」并改名「显示底部命令行」（2.1.27）。
- 2026-12-09 用户反馈 2.1.45「接管访达打开」点不动、显示置灰；定位为 LS 未重认 bundle 记录（Set 返回 `kLSNotAnApplicationErr`）+ `Enable()` 失败前置脏值。2.1.46 改为 set 前 `LSRegisterURL(..., true)`、成功后才落盘、失败弹窗带错误码，设置页每次出现都刷新状态并显式 `enabled = YES`。
- 2026-12-09 2.1.46 在用户机真机构建失败：`loadViewIfNeeded` 是 macOS 14+、部署目标 13.0 + `-Wunguarded-availability-new`/`-Werror` → 2.1.47 改为 `(void)self.view`；同一轮补齐预检参数（`-Wunguarded-availability-new -target arm64-apple-macos13.0`），两文件 rc=0。
- 2026-12-09 用户点开关弹出「Launch Services 错误码 -50」；ctypes 实测旧 LS set API 对所有 role mask 恒 -50（连设成当前值都不行）→ 2.1.48 改走 `NSWorkspace` content-type API，`Enable`/`Disable` 异步 + 后台轮询，失败弹窗补「拷贝命令」按钮与完整 `lsregister` 路径。
- 2026-12-09 2.1.48 弹窗报「-10811」——实际是我们自己轮询超时抛的 `kLSNotAnApplicationErr`，系统真实 `NSError` 被同步包装丢掉；2.1.49 改为设置页直接接 `NSWorkspace` completion handler，弹窗显示 `localizedDescription` / domain / code，并区分「请求被接受但未落地」。
- 2026-12-09 用户反馈「点工作区条目整个窗口位置会变」；根因是 `-applyWorkspaceAtIndex:` 恢复存储 frame → 2.1.50 去掉 frame 的读写，切换工作区只改面板/标签页状态。
- 2026-12-09 用户要求「当前工作区条目要有选中感」；2.1.51 给当前工作区用 `.fill` 变体 + 加粗字重，并把活动索引持久化到 `filePanel.activeWorkspaceIndex`（原先只存内存，冷启动恒为 -1）。
- 2026-12-09 实心 + 加粗仍不够显眼；2.1.52 把当前工作区的图标改用 `labelColor`（浅色外观 = 黑、深色外观自动反白），其它工作区保持彩色空心。
- 2026-12-10 用户指出工作区条目不能重命名；2.1.53 补「重命名工作区…」（预填当前名、校验空名/重名、只改 `name`，`state`/`icon` 保留），并补 zh-Hans 本地化。
- 2026-12-11 2.1.55（文件列表展开三角，轻量版：箭头 + 侧栏树定位）与 2.1.56（工作区上移/下移）落地；**注：此前声称发布的「2.1.54 工作区排序」实际未实现也未提交，本轮补齐并改用 2.1.56 编号**。
- 2026-12-11 用户截图指出展开标记「实心且时有时无」、工作区排序菜单仍是英文；2.1.57 改为按 `item.IsDir()` 现场推导 + 描边 chevron，并补 `Move Workspace Up/Down` 两条 zh-Hans。
- 2026-12-11 用户反馈「点箭头跟双击效果一样」；2.1.58 重写 `PanelListViewTableView.mouseDown:` 的命中判定（固定第 0 列 + 表格坐标系量 21pt 槽位 + `item.IsDir()` 兜底），修掉 2.1.57 的静默失败；2.1.59 再把定位从「固定第 0 列」改为按类型找名称列视图，兼容列拖拽重排；但两版都不生效，2.1.60 查明事件链根本不经过表格的 `mouseDown:`，改在 `PanelListViewNameView -mouseDown:` 里拦截（命中 21pt 槽位 + 该行是文件夹 → 发侧栏定位通知并吃掉点击）。「就地插行展开」仍待用户决定是否做（需显示行映射层，估 500–900 行）。
- 后续可继续：TC 风格状态栏、目录比较 / 同步、每栏独立树、树的右键菜单与收藏分组。

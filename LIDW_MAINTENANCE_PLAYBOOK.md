# Nimble Commander-wl 维护作业手册（内部）

> ⚠️ **内部文档，不推公开 fork**：含本机绝对路径、token 获取方式、上游沟通的内部判断。只放本地源码根目录。
>
> **用途**：把「独立 fork 维护 + 持续吸收上游」这条路线，变成下次可以照着敲的流程。
> **维护基线**：2.1.37（tag `lidw-v2.1.37`，上游合并基线 `f2cfc146`）。
> **配套文档**：功能清单 + 42 条踩坑 → `LIDW_IMPROVEMENTS.md`；已完成任务的版本/commit 索引 → `LIDW_TASK_ARCHIVE.md`；打包脚本 → `Scripts/package_lidw.sh`。
> **更新节奏**：每次发版后把版本号、基线 sha、命令里的变化同步到本手册顶部。

---

## 一、战略：两条腿走路，互不依赖

用户 2026-11-30 定的长期路线，照这个执行，不要再犹豫要不要给上游提功能 PR：

1. **不再把功能合入上游当预期**。PR #4 / #5 都被 `cfanmaoli` 关闭（未合并），维护者明确表态：新功能和界面交互类改动这个阶段可能不收，**与代码质量无关**，建议先开 Issue 沟通方向。再提功能 PR 是纯消耗。
2. **上游愿意收的小 fix 就提，不收就自己发**。`Issue #6`（https://github.com/cfanmaoli/nimble-commander/issues/6 ）是常态化沟通渠道，等回复再定是否提小 fix；只提纯 bugfix 小 PR，功能类先开 Issue。
3. **上游有好东西就合过来**。2.1.37 合的 6 个性能/稳定性提交（流式加载 / arena / FSEvents 缓存）就是第一次实操，以后照流程 A 做。
4. **独立维护合规无忧**。GPL-3.0 允许独立 fork；`lidwt721/nimble-commander` 已升级为独立项目定位（描述/主页/topics 更新为 Nimble Commander-wl，中英 README 各加「Relationship with upstream / 与上游的关系」章节，保留 Michael Kazakov 原始版权 + wl 贡献者署名）。保留 GitHub fork 关系，便于标明来源与一键同步。

---

## 二、固定坐标（动手前先核对，别凭记忆）

| 项 | 值 |
|---|---|
| 本地源码 | `/Users/lidw/workfolw/opensourcecode/nimble-commander-fork` |
| 工作分支 | `lidw-local-2.1`（跟踪 `fork/main`，当前 ahead 9） |
| 自用 fork | `lidwt721/nimble-commander`，远端 main = `dc80370db`（2.1.37 + 关系文档） |
| 上游 | `cfanmaoli/nimble-commander`，main = `f2cfc146`（已合并基线） |
| 上一个合并基线 | `fd1bab351`（2.1.32） |
| 临时 fetch ref | `refs/remotes/upstream-direct/main`（直连 fetch 用） |
| 版本来源 | `Scripts/package_lidw.sh` 顶部 `VERSION`（文档头可能滞后，以此为准） |
| 安装位置 | `/Applications/Nimble Commander(lidwt).app`（唯一安装；bundle id `com.magnumbytes.nimblecommander.lidw`，签名 `Vorssaint Utils Signing`，内部产品名 `Nimble Commander-wl`） |
| GitHub token | 钥匙串 `security find-internet-password -s github.com -w`，账号 `lidwt721`（`gh` 未登录，别用） |
| 网络 | git / 网页时好时坏（曾 502 / gh-proxy 失效）；**GitHub API 稳定可用**。git 用 `-c 'url.https://github.com/.insteadOf=https://github.com/'` 覆盖失效的 eo.gh-proxy 重写后直连可用，push 用带 token 的 URL |
| 工作区记忆 | `/Users/lidw/WorkBuddy/spaces/2026_11_21_19-52-31/.workbuddy/memory/`（`MEMORY.md` 顶部状态 + 每日日志） |

**绝不做的三件事**：
- 别直接 `git merge origin/main`（本地历史与上游无共同祖先，`17f7f1ed8` 是快照提交）；只在重建链上三方合并。
- 别从旧分支捞回 `LetsMove.framework`、`PFMoveToApplicationsShim.*`、`UTIImpl.cpp`（上游 2.0 已删，捞回必编译冲突）。
- 别直接 push 本地 `pr-upstream`（停在 `a2e85a3`，parent 是自用 `4546cc7`，会混进大量删除）；要提 PR 走 GitHub API 构造干净提交，不 force push、不改写已推送历史。

---

## 三、流程 A：同步上游新代码（用户说「远程有更新了」就走这套）

按顺序做，别即兴。

### A1. 探测（API，稳定）

```sh
TOKEN=$(security find-internet-password -s github.com -w 2>/dev/null | tr -d '\n')
API="https://api.github.com/repos/cfanmaoli/nimble-commander"

# 上游 main 当前 sha，与手册里的 f2cfc146 比
curl -sS --max-time 30 -H "Authorization: Bearer $TOKEN" "$API/commits/main" \
  | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("sha"), d.get("commit",{}).get("committer",{}).get("date"))'

# 探方向 Issue 有无回复
curl -sS --max-time 30 -H "Authorization: Bearer $TOKEN" "$API/issues/6" \
  | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("state"), d.get("comments"))'
```

### A2. 判断

- 上游无新 commit → **什么都不做**，告知用户，不要为了"有事做"硬合。
- 有新 commit → 继续 A3。

### A3. 直连 fetch + 算交集

```sh
REPO="/Users/lidw/workfolw/opensourcecode/nimble-commander-fork"

git -C "$REPO" -c 'url.https://github.com/.insteadOf=https://github.com/' \
  fetch https://github.com/cfanmaoli/nimble-commander.git main:refs/remotes/upstream-direct/main

git -C "$REPO" rev-parse refs/remotes/upstream-direct/main
git -C "$REPO" merge-base HEAD refs/remotes/upstream-direct/main   # 应仍是 fd1bab351
git -C "$REPO" rev-list --count HEAD..refs/remotes/upstream-direct/main  # 待合提交数
```

算「本地改过 ∩ 上游改过」的交集，决定要不要逐 hunk：

```sh
BASE=$(git -C "$REPO" merge-base HEAD refs/remotes/upstream-direct/main)
git -C "$REPO" diff --name-only "$BASE"..HEAD | sort > /tmp/lidw_local_files.txt
curl -sS --max-time 30 -H "Authorization: Bearer $TOKEN" \
  "$API/compare/$BASE...$(git -C "$REPO" rev-parse refs/remotes/upstream-direct/main)" \
  | python3 -c 'import sys,json; d=json.load(sys.stdin); [print(f["filename"]) for f in d.get("files",[])]' \
  | sort > /tmp/upstream_files.txt
comm -12 /tmp/lidw_local_files.txt /tmp/upstream_files.txt
```

### A4. 预演合并（零冲突才放心）

```sh
git -C "$REPO" merge-tree --write-tree HEAD refs/remotes/upstream-direct/main
```

只输出一个 tree sha = 零冲突；出现 `CONFLICT` 就逐 hunk 处理，**不要整文件覆盖**（2.1.32 曾整份覆盖 `PanelView.mm`，把上游新版 `.h` 配旧 `.mm`，报 `-Wincomplete-implementation`）。

需重点盯的自用交集文件：`GoToFolder.mm`（2.1.14 补过 `..` 的 `return`，别被覆盖）、`MainWindowFilePanelState.mm`、`ContextMenu.mm`、`TabContextMenu.mm`、ToolbarDelegate、`PanelListView.mm`。JSON 类（`Localizable.xcstrings` / `FilePanelsContextMenu.xcstrings`）按 key 合并，别跑文本合并。

### A5. 执行合并

```sh
git -C "$REPO" merge --no-ff \
  -m "Merge upstream <sha>: N commits (base <base>)" \
  refs/remotes/upstream-direct/main
```

2.1.37 这次零冲突：51 文件 +3187/-638，merge commit `eb705dcc5`。

### A6. 捞回自用文件（若合并方式换了基线）

```sh
git -C "$REPO" checkout <branch> -- \
  Scripts/package_lidw.sh LIDW_IMPROVEMENTS.md LIDW_Screenshots/
```

⚠️ 只捞这三处，**绝不捞回** `LetsMove.framework`、`PFMoveToApplicationsShim.*`、`UTIImpl.cpp`。偏好 key 已中性化为 `nc.*`，保持不动。

### A7. 发版

转流程 B。

---

## 四、流程 B：自用改动 → 发版（每次改动递增一个小版本）

### B1. 升版本

改 `Scripts/package_lidw.sh` 顶部：

```sh
VERSION="2.1.X"
```

### B2. 编译验证

最可靠是让打包脚本跑完整 `xcodebuild`（编译失败会直接暴露）：

```sh
cd /Users/lidw/workfolw/opensourcecode/nimble-commander-fork
./Scripts/package_lidw.sh --install > /tmp/lidw_build.log 2>&1
```

⚠️ sandbox 里直接跑 xcodebuild 可能被拦，此时用 Xcode 留下的响应文件逐文件预检（与真机编译等价）：

```sh
cd Source/NimbleCommander
clang++ @<DerivedData>/Build/Intermediates.noindex/.../Objects-normal/arm64/*-common-args.resp \
  -x objective-c++ -c <file>.mm -o /tmp/x.o
```

本地 clang 预检要带 `-mmacosx-version-min=13.0 -Wshorten-64-to-32 -Wundeclared-selector -Wobjc-missing-property-synthesis`，否则漏报（见踩坑 22、27）。

### B3. 验收四件套

```sh
/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "/Applications/Nimble Commander(lidwt).app/Contents/Info.plist"
codesign --verify --deep --strict "/Applications/Nimble Commander(lidwt).app"
/System/Library/CoreServices/pbs -dump_pboard 2>/dev/null | grep -i 'nimble commander' | sort -u
# 只应剩两条：Open Folder in Nimble Commander(lidwt) / Reveal in Nimble Commander(lidwt)
```

再重启 app 截图（**先 pkill 旧进程**，`open -a` 对已在运行的 app 只激活、不重跑迁移逻辑）：

```sh
pkill -f 'Contents/MacOS/Nimble Commander-wl' 2>/dev/null || true
sleep 2
open -a "/Applications/Nimble Commander(lidwt).app"
sleep 4
screencapture -x /tmp/nc-verify.png
```

截图核对：左侧四区侧栏、双栏多标签、顶部工具栏、底部命令行、文件列表，无空白/错乱/崩溃。

### B4. 清 raw 残留

```sh
APP_RAW="<DerivedData>/Build/Products/Release_Unsigned/Nimble Commander-wl.app"
LSREG="/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister"
"$LSREG" -u "$APP_RAW" >/dev/null 2>&1 || true
rm -rf "$APP_RAW" 2>/dev/null || true
/System/Library/CoreServices/pbs -flush 2>/dev/null || true
```

⚠️ `--no-build` 坑：raw zip 用 `--keepParent` 压、顶层带 `Nimble Commander-Fork.app/`，必须先解压到临时目录再 mv 内层 bundle 到 `$APP_RAW`，按 `Contents/Info.plist` 是否存在判断（脚本 2.1.4 已修）。

### B5. 提交 + tag + 推 fork

```sh
REPO="/Users/lidw/workfolw/opensourcecode/nimble-commander-fork"
git -C "$REPO" add -- Scripts/package_lidw.sh LIDW_IMPROVEMENTS.md   # 精确路径
git -C "$REPO" commit -m "feat(lidw): <说明> (2.1.X)"
git -C "$REPO" tag lidw-v2.1.X

TOKEN=$(security find-internet-password -s github.com -w 2>/dev/null | tr -d '\n')
GIT_TERMINAL_PROMPT=0 git -C "$REPO" -c 'url.https://github.com/.insteadOf=https://github.com/' \
  push "https://lidwt721:${TOKEN}@github.com/lidwt721/nimble-commander.git" HEAD:refs/heads/main
```

提交时排除 `.openidea/`（IDE 生成）和 `LIDW_TASK_*.md`（历史任务记录，未跟踪）。push 输出里 token 会被替换，别贴原文。

### B6. 收尾（别忘了）

- `LIDW_IMPROVEMENTS.md`：头部版本、功能表加行、tag 列表、踩坑（如有）。
- 工作区 `MEMORY.md`：顶部当前版本/tag/基线、提交链、Issue 状态；当日日志 append。
- 本手册顶部「维护基线」同步更新。

---

## 五、上游互动规则

| 场景 | 做法 |
|---|---|
| 新功能 / 界面交互改动 | **不提 PR**。自用版直接发，README 已声明独立维护。 |
| 纯 bugfix / 稳定性 / 性能 | 可先开 Issue 问（Issue #6 已发），确认方向再提小 PR；用 GitHub API 构造基于上游 main 的干净提交，不 force push。 |
| 上游关闭 PR / 拒绝 | 尊重决定，不辩解，不问「为什么」。继续双轨：自己发 + 持续合上游。 |
| 上游有新提交 | 走流程 A，白拿性能收益。 |

---

## 六、踩坑速查（完整 42 条见 `LIDW_IMPROVEMENTS.md` 第三节）

最高频、最容易再犯的：

1. **工具栏加新按钮用插入式迁移**（2.1.5）：给新的 `nc.*.inserted` key 做一次性插入，不删 `NSToolbar Configuration FilePanelsToolbar` 整份配置，否则用户排序和自定义按钮全丢；key 只插不删、永不 bump。验证先 pkill 旧进程。
2. **toolbar item 要显式 weak target**（2.1.4）：`MainWindowFilePanelState` 不在响应链上，`sendAction:to:nil` 返回 NO。
3. **`@property` 必须显式 `@synthesize`**（2.1.2 / 2.1.17）：`-Werror -Wobjc-missing-property-synthesis`，block 属性也算。
4. **`std::min` 别混 `int` / `NSInteger`**（2.1.7）：模板推导冲突，显式 `std::min<NSInteger>`。
5. **右键菜单加项**：面板右键不移动光标，要自己设 `view.curpos`；`startFieldEditorRenaming` 要 `dispatch_to_main_queue` 延后，否则被 `menuDidClose:` 拆掉。
6. **复制/移动标签页要新建标签页**，用 `loadListing:` 而不是 `GoToDirWithContext:`；本侧只剩一个标签页时别关。
7. **`..` 不能直接复用 `item.Path()`**（2.1.14）：dotdot 条目返回的是当前目录，必须走 `GoToEnclosingFolder` 且分支后 `return`。
8. **`NSOutlineView` / `NSTableView` 必须用 `NSScrollView` 包住**（2.1.13 / 2.1.15），且不要关 autoresizing，否则撑大窗口或无法滚动。
9. **写 `NSUserDefaults` 会同步回调**（2.1.25）：写期间置标志抑制 `onUserDefaultsChanged` 重建 UI，否则「只能展开不能收起」。
10. **验证技巧**：CGEvent 坐标点击/Unicode 注入不稳（System Events -10004）；`lldb -p <pid>` 拿对象后 `performSelector:` / `valueForKey:` 最可靠；`screencapture -x` 截图。

---

## 七、一句话检查清单（发版前逐条打勾）

- [ ] `VERSION`  incremented，`BUILD SUCCEEDED`
- [ ] 安装版版本号 = `VERSION`，`codesign --verify --deep --strict` 通过
- [ ] pbs 只剩 lidwt 两条服务，raw 产物已清
- [ ] 截图确认侧栏 / 双栏 / 工具栏 / 命令行无回退
- [ ] 精确路径提交，tag `lidw-v2.1.X`，已推 fork/main
- [ ] `LIDW_IMPROVEMENTS.md`、工作区 `MEMORY.md`、本手册顶部版本已同步

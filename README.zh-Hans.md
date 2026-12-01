[![Build and Test](https://github.com/cfanmaoli/nimble-commander/actions/workflows/build.yml/badge.svg)](https://github.com/cfanmaoli/nimble-commander/actions/workflows/build.yml)

# Nimble Commander-wl

[English](README.md) | **简体中文**

Nimble Commander-wl 是 [Nimble Commander](https://github.com/mikekazakov/nimble-commander) 的社区维护分支。
Nimble Commander 是一款面向 macOS 的免费双栏文件管理器，主打速度、纯键盘操作和可定制性。

上游在 1.9.0 发布后停止维护，本分支从该版本继续。界面、文档和文件格式沿用上游，只改了应用名称，
以免和原项目混淆。

项目网站（含下载与更新说明）：[cfanmaoli.github.io/nc-website](https://cfanmaoli.github.io/nc-website/)。

![](Docs/nc.png)

## 默认就是中文

本分支内置简体中文本地化，开箱即用：

- 菜单、偏好设置、各文件操作对话框、错误提示、权限申请等界面文案都已翻译，约 1,460 条字符串。
- 在中文系统上安装后直接显示中文界面，**不需要**另外下载语言包或重新编译。
- 应用只内置英文和简体中文；其它语言请到 [nc-language](https://github.com/cfanmaoli/nc-language) 仓库
  下载对应的 JSON 文件，再到 **偏好设置 → 语言** 导入并重启即可。
- 想参与翻译：语言文件集中放在 [nc-language](https://github.com/cfanmaoli/nc-language) 仓库，
  克隆后修改 `languages/en.json` 并提交 PR；也可以在本机导出 JSON、翻译后导入预览。不需要 Xcode。

更新日志有中文版：[WHATS_NEW.zh-Hans.md](WHATS_NEW.zh-Hans.md)（[English](WHATS_NEW.md)）；用户手册见 [Docs/Help.zh-Hans.md](Docs/Help.zh-Hans.md)。部分开发文档仍只有英文，欢迎补充。

## 本分支的改动

- **仅支持 Apple Silicon** —— 应用本身和所有随附的静态库都只构建 arm64，不再支持 Intel。
- **语言包** —— 应用只内置英文和简体中文；其它语言的翻译集中在
  [nc-language](https://github.com/cfanmaoli/nc-language) 仓库，下载 JSON 后在 *偏好设置 → 语言* 导入即可，
  不需要 Xcode、重新编译或重新签名。详见 [Tools/language-packs.md](Tools/language-packs.md)。
- **更多内置主题** —— 在原有的 Light、Dark、Classic 之外，新增 Solarized（亮/暗）、Nord、Dracula、
  Gruvbox（亮/暗）、One Dark、Tokyo Night、Catppuccin（Mocha/Latte）、GitHub Dark 和 Monokai。
- **平铺视图** —— `显示 > 平铺`（快捷键 `Option + Command + B`）把当前目录及其所有子目录里的文件和文件夹
  一次性列在同一个面板里，处理层级很深的目录时不用来回进出。
- **支持废纸篓** —— 可以浏览 `~/.Trash` 和各磁盘的废纸篓（`/Volumes/*/.Trashes/<uid>`），一次清空全部，
  也可以把条目放回原来的位置。
- **可选的 RAR 支持** —— RAR 归档默认通过 libarchive 读取。如果需要完整的 RAR 支持（solid 压缩包、加密头与
  加密数据、多卷），可安装独立的 [ncrar-helper.app](https://github.com/cfanmaoli/ncrar-helper/releases)
  组件：它自己的代码采用 MIT 许可证，内置的 UnRAR 源码仍遵循 UnRAR 许可证；应用本身仍不包含任何专有代码。
  安装后在 *偏好设置 → 压缩* 中启用，同一面板会显示是否已安装及版本号。详见
  [Docs/RarSupport.md](Docs/RarSupport.md)。
- **压缩设置** —— 压缩对话框默认使用的归档格式（zip、7z、tar）、算法与级别都可以在
  *偏好设置 → 压缩* 里设置。
- **零散修复** —— 归档扫描可取消、快速过滤支持拼音首字母、快速过滤新增正则表达式模式、鼠标侧键前进/后退，
  以及用本地证书签名后依然可用的特权助手。


## 自用增强

在上面这些改动之外，本仓库还带一组自用的重度使用向功能，完整的改动记录见
[LIDW_IMPROVEMENTS.md](LIDW_IMPROVEMENTS.md)。简要版：

- **侧栏** —— 左侧常驻侧栏，把「收藏」「最近访问」「目录树」拆成独立分区。分区可以拖动换顺序；
  分区顺序、展开/折叠状态（以及目录树展开到了第几层）都会记住，宽度可拖拽并记忆。
- **命名工作区** —— 把当前的分栏与标签页布局存成名字，之后从侧栏一键切回。
- **命令行与命令面板** —— 底部 TC 风格命令行（输入路径、`!命令`、`?面板`、`>常用目录`），
  `Cmd+Shift+P` 打开可搜索的命令面板，路径栏可直接编辑。
- **标签页菜单** —— 在标签页右键菜单里把标签页发送/复制到另一栏，或复制出一个同样的标签页。
- **列表视图** —— 智能日期（「今天 14:32」「昨天 09:10」「周三 17:24」）与大小比例条，
  两者都在 *偏好设置 → 面板 → 行为* 里开关。
- **修复** —— `..` 能正常返回上级、目录树展开后可以滚动、折叠节点不再自动弹开、窗口保持可纵向缩放。

自用版打包脚本是 `Scripts/package_lidw.sh`：用本地证书签名，装到独立的 app 包，可以和普通版本并存。
以上功能都是可选的，文件格式与写盘行为没有任何变化。

## 海量目录下的性能

本分支还包含一组针对几十万条目目录的优化（以 100 万条目的目录为基准）。工程推理见
[Docs/Performance.md](Docs/Performance.md)，当前测量见
[Scripts/perf/README.md](Scripts/perf/README.md)，简表如下：

| | 之前 | 现在 |
|---|---|---|
| 100 万条目目录的首屏 | ~2.2 s | **~0.4 s**（先显示 4,096 行，其余继续流式加载）|
| 100 万条目目录里的单次变化 | 2.4 s（默认视图设置下整目录重载）| **~135 ms**（路径级 FSEvents + 增量补丁）|
| 完整打开 100 万条目目录 | ~5.7 s CPU | **~3.5 s 墙钟**，其中 2.67 s 是内核枚举 |
| 物理内存（100 万条目）| ~650 MB | **~620 MB**（列表自身约 81 MB）|

以上数字是在 1.9.3c、Apple M5 Ultra / 96 GB / macOS 27.2.1、外置 APFS 卷、100 万文件、预热缓存的条件下重新测得的。20 万文件且每个文件都带扩展属性时约 2.1 s（没有 xattr 时约 0.85 s），因为 Finder 标签读取需要逐个打开文件；其他数据集与细节见
[Scripts/perf/README.md](Scripts/perf/README.md)。

平铺视图与“查找文件”面板也各有快路径（列式树枚举、并行的文件名/内容搜索），测量与实现在
[Docs/VFS-Peel-Evaluation.md](Docs/VFS-Peel-Evaluation.md)。
## 从源码编译

见 [Docs/Building.md](Docs/Building.md)。随附的第三方库已经为 arm64 预编译好，需要自己重建时运行
`3rd_Party/bootstrap.sh`。

## 文档

用户手册见 [Docs/Help.md](Docs/Help.md)（英文）。

## 更新日志

每个版本的改动见 [WHATS_NEW.zh-Hans.md](WHATS_NEW.zh-Hans.md)（[English](WHATS_NEW.md)）。

## 参与贡献

欢迎提交代码、报告问题和贡献翻译 —— 见 [CONTRIBUTING.md](CONTRIBUTING.md)。
本项目由 DeepSeek 在人工全程监督与审查下编写。

### 与上游的关系

本仓库是 [cfanmaoli/nimble-commander](https://github.com/cfanmaoli/nimble-commander) 的**独立维护分支**，最初源自 Michael Kazakov 的 Nimble Commander。本项目以 GPLv3 发布（见下），保留原始版权，我们的改动署名 Nimble Commander-wl 贡献者。

我们专注于上游当前不接受的功能与交互改动；同时**持续合并上游的改进**：上游的修复与性能工作在这里同样受欢迎，会被合入到我们的本地改动之上。若上游愿意接受某个小而独立的修复，我们会先在 Issue 中沟通并向上游提议；较大的功能则留在本分支。如果你想跟随上游，请直接使用上游仓库。

## 许可证

Nimble Commander-wl 以 GNU 通用公共许可证第 3 版发布。
版权所有 (C) 2013-2026 Michael Kazakov，以及 Nimble Commander-wl 的各位贡献者对其改动的部分。

可选的 RAR 支持组件（`ncrar-helper.app`）是独立程序：它自己的代码采用 MIT 许可证，内置的 UnRAR 源码由
RARLAB 以 UnRAR 许可证分发；它不属于本应用，也不受 GPLv3 约束。

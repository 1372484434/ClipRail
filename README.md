<p align="center"><img width="112" height="112" alt="ClipRail" src="website/assets/cliprail.png"></p>

# ClipRail · macOS 菜单栏截图工具

[官网与双平台下载](https://cliprail.motionxian.com/) · [下载 Mac 开发版](https://github.com/1372484434/ClipRail/releases/download/v0.2.0/ClipRail-0.2.0.dmg) · [SHA-256](https://github.com/1372484434/ClipRail/releases/download/v0.2.0/SHA256SUMS.txt) · [开发指南](CONTRIBUTING.md) · [Windows 版仓库](https://github.com/1372484434/ClipRail-Windows)

> 当前开发版仅使用本地临时签名，未经 Apple 公证。macOS 可能会阻止运行。也可以用 Xcode 直接从源码构建。

ClipRail 0.2.0 基于 [Tendedero 2.2.0](https://github.com/alejandrobujan/tendedero/tree/v2.2.0) 开发，使用 Swift、AppKit、SwiftUI 和 Vision。支持 macOS 14 及以上版本。应用在菜单栏显示一叠卡片的图标。

[![ClipRail 交互演示](docs/cliprail-demo.jpg)](https://cliprail.motionxian.com/)

## 先运行起来

1. 如果 Tendedero 正在运行，先从它的菜单栏退出。两款应用使用相同的默认快捷键，也都能修改 macOS 截图设置。
2. 下载磁盘映像后，将 ClipRail 拖入「应用程序」并打开。已在本地构建时可打开 `build/ClipRail.app`。要调试，请用 Xcode 打开 [ClipRail.xcodeproj](ClipRail.xcodeproj)，选择 **ClipRail → My Mac**，按 **⌘R**。一次运行一个版本。
3. 首次体验可以先对截图接管和剪贴板收集选择「以后再说」。允许访问当前截图目录后，用 **⇧⌘4** 截一张图并等它保存到文件夹。将鼠标停在菜单栏中间，或按 **⌃⌥T**。
4. 点击卡片复制，长按进入标记，按住 Shift 点击多选，按空格快速查看，或拖到其他应用中。按 **⌃⌥F** 搜索截图文字、便签和链接，按回车复制最新的匹配项。

如果系统截图当前只写入剪贴板，文件夹里不会产生截图。可以在 **⇧⌘5 → 选项** 中查看保存位置。也可以在访达中右键点一张测试图片，通过「服务 → 挂到 ClipRail」手动加入。

## 新建便签、挂载文件与关联备忘录

- 按 **⌃⌥N** 或点顶部栏的 **＋**，输入文字后按 **⌘回车**。便签会固定在栏上，不用先复制文字。
- 把本地文件拖到回形针，或选「挂载原文件…」。支持图片、PDF、MOV、MP4 和不超过 1 MB 的文本文件，包括 TXT、Markdown 和 RTF。双击卡片回到原应用编辑，保存后卡片自动刷新。移走或改名后需要重新挂载。取下卡片保留原件。
- 在苹果「备忘录」里选中一条未加密的笔记，在 ClipRail 菜单点「关联选中的苹果备忘录…」。首次使用时按系统提示允许自动化。单击卡片复制纯文本，双击回到备忘录编辑。备忘录运行时定期更新，退出备忘录后预览会清空。取消授权可在「系统设置 → 隐私与安全性 → 自动化」中操作。
- 在「按步骤分享…」里按讲解顺序点选至多 99 张图片，导出带编号的副本，或复制导出文件。副本保留图片元数据。分享前请检查画面和文件信息。
- 勾选「暂停自动收集」暂停新截图和剪贴板卡片。已关联的文件与笔记仍会更新。

[Windows 版](https://github.com/1372484434/ClipRail-Windows) 也可以新建便签、挂载文件、搜索和按步骤分享。记事本需先将文档保存成本地文本文件。截图文字识别目前仅 Mac 支持。

## 了解数据去向

| 选项 | 作用 |
| --- | --- |
| 截图 → 接管截图 | 开启后更改 macOS 截图和录屏保存位置，关闭浮动缩略图。默认保存到 `~/Pictures/ClipRail/`。正常退出或关闭接管时尝试恢复原设置。 |
| 挂上复制的内容 | 按需开启图片、文字、链接。开启后，副本会写进本机 `~/Library/Application Support/ClipRail/` 下的 Screenshots 或 Notes。测试时可用无敏感信息的文字。 |
| 在晾衣绳上搜索 | 用 Vision 在本机识别图中文字。索引保存在上述目录的 `SearchIndex.json`。 |
| 手写便签与挂载文件 | 新建的便签以本地文本保存。挂载文件会记录原路径，打开和编辑原文件会影响原件。 |
| 苹果备忘录 | 仅关联所选笔记，保存关联 ID 和占位文件。标题和正文仅用于内存预览与搜索，主动复制会写入系统剪贴板。解除关联不删除原笔记。 |
| 移除卡片 | ClipRail 自管目录中的截图和剪贴板副本可能会被移到废纸篓。自选的外部目录中的文件会保留。可将鼠标留在绳上按 ⌘Z 撤销。 |

开发版将「登录时打开」默认设为未勾选。调试时如已开启接管，请从菜单栏正常退出 ClipRail，直接在 Xcode 中强制停止进程可能跳过系统设置恢复。调试版和本地安装包共用 `local.cliprail.ClipRail` 这一应用标识和数据。

## 在终端构建

在项目根目录执行下列命令。使用本机 Xcode，无第三方 Swift 包依赖。

```sh
scripts/build-app.sh release
scripts/check-app.sh
open build/ClipRail.app
```

- `scripts/build-app.sh debug` 构建带调试信息的通用应用。
- `scripts/make-dmg.sh` 重新构建并生成 `build/ClipRail-0.2.0.dmg`，校验磁盘映像后输出 SHA-256。
- `scripts/test-workspace.sh` 用模拟的备忘录事件和临时图片验证关联、权限、解除关联和按步骤导出。另有 `scripts/test-selection.sh`、`scripts/test-inbox.sh` 和 `scripts/test-reveal.sh`。
- `swift build` 只编译可执行文件。完整的图标、语言资源和访达服务由 Xcode 工程或打包脚本装入应用。
- 本地构建默认使用临时签名，尚未经过 Apple 公证。新构建可能再次请求文件夹访问权限。菜单中的 Tendedero 更新入口查询的是上游版本。

## 网站与下载

官网位于 [website](website)，使用原生 HTML、CSS 和 JavaScript。网页演示只截取页面里的壁纸或模拟窗口，使用者点击复制时才将内容写入剪贴板。它不会读取本机的屏幕画面或剪贴板历史。

官网会在浏览器内推荐对应的桌面版本，始终提供 Mac 和 Windows 两个下载入口。构建时核对两个 GitHub 发行包的 SHA-256，保留 0.1.0 的下载地址。详见[官网构建与本地预览](docs/website-build.md)。

## 开始修改

先看[二次开发指南](CONTRIBUTING.md)，里面有截图从保存到显示的调用路径、适合下断点的位置和测试方法。

上游作者为 Alejandro Buján。源码使用 [MIT 许可](LICENSE)，仓库与构建产物均保留原版权声明。上游名称、图标和宣传图片不在源码许可范围内。ClipRail 采用独立名称、自绘图标和数据目录，与上游作者没有隶属关系。

# ClipRail 二次开发指南

## 跟一张截图走一遍

打开 [Xcode 工程](ClipRail.xcodeproj)，在 [AppDelegate.swift](Sources/ClipRail/AppDelegate.swift) 的 `hangCapture` 和 [Line.swift](Sources/ClipRail/Line.swift) 的 `hang` 各下一个断点。启动后保存一张测试截图，观察文件地址、卡片 ID 和数组顺序。

1. [main.swift](Sources/ClipRail/main.swift) 创建菜单栏应用，`AppDelegate.applicationDidFinishLaunching` 连接窗口、事件监听、搜索和菜单。
2. [ScreenshotWatcher.swift](Sources/ClipRail/ScreenshotWatcher.swift) 监听目录变化，等文件写入后通过 `onNew` 上报给 `hangCapture`。桌面目录还会检查截图标记。[ClipboardWatcher.swift](Sources/ClipRail/ClipboardWatcher.swift) 只有开启对应选项才会处理新复制的内容。
3. `hangCapture` 排除重复事件和刚刚导出的文件，选择屏幕，再交给 `Line.hang` 创建带缩略图的 `Pegged`。模型通过 `@Published items` 通知 SwiftUI 刷新。
4. [LineView.swift](Sources/ClipRail/LineView.swift) 计算绳子与卡片的位置，[PeggedView.swift](Sources/ClipRail/PeggedView.swift) 绘制卡片，[LinePanel.swift](Sources/ClipRail/LinePanel.swift) 在屏幕顶部显示透明窗口。鼠标事件交由 [GrabArea.swift](Sources/ClipRail/GrabArea.swift) 处理。
5. [SearchIndex.swift](Sources/ClipRail/SearchIndex.swift) 在后台用 Vision 识别文字。搜索时，`Line.shown` 按查询词筛选卡片。

## 第一次改动可以从卡片尺寸开始

在 `LineView.swift` 的 `Layout.Size.scale` 中将 `large` 从 `1.35` 改为 `1.5`。按 ⌘R，选择菜单栏的「大小 → 大」，用同一张图观察变化。再切换回「中」，确认原尺寸保持不变。这个练习只涉及显示层。

| 想修改的功能 | 建议从这里读起 |
| --- | --- |
| 菜单、首次提示与菜单栏图标 | `AppDelegate.swift` 的 `menuNeedsUpdate`、`offerInbox`、`updateStatusIcon` |
| 呼出范围、延时和快捷键 | `RevealArea.swift`、`RevealOverlay.swift`、`HotKey.swift` |
| 截图飞入动画、卡片摆动和悬停缩放 | `CaptureFlight.swift`、`PeggedView.swift`、`Zoom.swift` |
| 复制、固定、移除、撤销和保存 | `Line.swift`、`GrabArea.swift`、`LibraryFiles.swift` |
| 截图位置与退出时恢复 | `Inbox.swift` 和 `InboxSettings.swift` |
| 富文本便签、Markdown 和链接 | `NoteSheet.swift` 和 `Markdown.swift` |
| 中文文案和访达服务 | `Sources/ClipRail/Resources/zh-Hans.lproj/` |
| 图标、版本和应用标识 | `scripts/make-icon.swift` 和 `App/Info.plist`。修改绘图后运行 `scripts/update-icon.sh`。修改应用标识时同步 Xcode 的 Product Bundle Identifier。 |

新建 Swift 文件时，放进 `Sources/ClipRail/` 并勾选 Xcode 的 ClipRail 目标。新增语言时，同步资源目录、Xcode 本地化分组和 Info.plist 中的语言列表。

## 检查改动

```sh
scripts/test-inbox.sh
scripts/test-reveal.sh
scripts/test-selection.sh
swift scripts/check-strings.swift
scripts/build-app.sh release
scripts/check-app.sh
```

前两组分别验证截图设置恢复和菜单栏触发区域。第三组会短暂打开原生测试窗口，用临时图片、专用剪贴板和临时目录模拟卡片操作及文件移动。它不接管真实截图，也不使用系统废纸篓。翻译脚本核对文案键，应用检查脚本验证签名、图标、服务名称、语言资源和许可文件。

正式使用前可手动检查多屏切换、截图目录授权、复制一段测试文字、搜索含中文的图片、拖入其他应用，以及退出后系统截图选项是否恢复。测试删除操作时请使用临时文件。

## 对照上游

本项目基于 [Tendedero v2.2.0](https://github.com/alejandrobujan/tendedero/tree/v2.2.0) 的源码（提交 `9a8da34`），采用独立的应用名称、图标、偏好设置和数据目录。原始源码位于上游的 `Sources/Tendedero/`。公开仓库使用独立的提交历史，保留上游版权声明与 MIT 许可。

如要发布，请保留 [LICENSE](LICENSE)，使用自己的发布身份、应用标识和更新地址。原项目的名称、图标和文档配图未用于 ClipRail 的品牌素材。

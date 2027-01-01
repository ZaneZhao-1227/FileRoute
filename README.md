<p align="center">
  <img src="Assets.xcassets/AppIcon.appiconset/route-128-2.png" width="112" height="112" alt="FileRoute" />
</p>

<h1 align="center">FileRoute</h1>

<p align="center">
  <strong>按住 ⌘ 拖动文件，常用文件夹就出现在指针旁。</strong><br />
  Hold ⌘ and drag in Finder to bring your favorite folders to the pointer.
</p>

<p align="center">
  <a href="#zh">简体中文</a> · <a href="#en">English</a> · <a href="#dev">开发与测试 / Development</a>
</p>

<a id="zh"></a>
## 简体中文

**v0.2.0 Crystal** · 拖动中松开 ⌘ 可隐藏面板，再按即可重新展开。Esc 会取消本轮。macOS 26 使用透明玻璃卡片，较早系统使用透明轮廓。详见[验收清单](验收.md)。

FileRoute 是一款 macOS 菜单栏工具。把「下载」里的讲义归到「微积分」，或把桌面截图放进「项目素材」，都可以在当前 Finder 窗口完成。

> [!IMPORTANT]
> 首次使用默认**移动**。想保留原件，请先在菜单栏将「归档方式」切换为「复制」。移出 iCloud 云盘会影响其他同步设备，建议先用临时文件试操作。

### 从源码运行

工程部署目标为 macOS 13.0。使用 Xcode 26 和 macOS 26 SDK 构建。macOS 26 上的卡片使用 Liquid Glass，较早版本使用系统材质。

```bash
git clone https://github.com/ZaneZhao-1227/FileRoute.git
cd FileRoute
open FileRoute.xcodeproj
```

已有工程可以直接打开 `FileRoute.xcodeproj`。在 Xcode 选择 **FileRoute → My Mac**，按 <kbd>⌘</kbd> + <kbd>R</kbd>。启动后在菜单栏找文件夹图标，应用没有常驻主窗口。若提示签名问题，请检查 Target 的 **Signing & Capabilities**。

### 第一次归档

1. 点击菜单栏文件夹图标，选择「添加文件夹…」，选一个测试目录。可以编辑显示名称、调整顺序，或在 Finder 中打开。修改显示名称不会重命名磁盘上的文件夹。
2. 在 Finder 选中一份测试文件，按住 <kbd>⌘</kbd> 开始拖动。面板出现后保持按键，移到目标卡片上，核对路径和「移动到」或「复制到」。
3. 卡片高亮后先松开鼠标，再松开 <kbd>⌘</kbd>。投放前按 <kbd>Esc</kbd> 可取消。松开 ⌘ 或在卡片外释放时，FileRoute 不接收投放，Finder 仍可能处理原拖动。

### 移动之后

| 情况 | 怎么做 |
| --- | --- |
| 拖错了目录 | 点击提示中的撤销圆环。4 秒后仍可在菜单中点「撤销上次移动」，恢复本次运行中最近一批成功移动的项目。 |
| 没有权限写回桌面 | 选择「撤销权限 → 授权原文件夹…」，选中桌面，再点撤销。目标目录失效时，从该位置的子菜单选择「重新授权…」。 |
| 已经有同名文件 | 选择取消或保留两份。保留两份会给新文件加编号。原位置被占用或检测到文件被修改时，撤销会跳过该项。 |
| 多个项目中只有部分成功 | 打开「查看最近结果…」检查每项原因。修复问题后点「仅重试失败项」，成功和主动跳过的项目不会再次处理。 |
| 找不到面板 | 先确认已经添加位置，在 Finder 中按住 ⌘ 拖动文件，并退出其他正在运行的 FileRoute 实例。 |

**适用范围** · 支持普通文件和文件夹。移动限同一磁盘卷，跨卷请切换到复制。请先下载 iCloud 项目并等待同步完成。链接、替身、应用包、网络卷等会被跳过，文件夹中含不支持的项目时可能跳过整个文件夹。

**权限与数据** · FileRoute 在本机保存目录书签、别名、顺序和操作模式。撤销记录和失败队列仅保留在本次运行中。退出前请核对结果。文件身份与元数据检查不能识别所有并发改动。

<a id="en"></a>
## English

**v0.2.0 Crystal** · Release and press ⌘ again during a drag to hide and reopen the panel. Esc cancels the current drag in FileRoute. Cards use clear glass on macOS 26 and transparent outlines on earlier systems.

FileRoute is a macOS menu bar app for filing items without opening a second Finder window. Save a course folder once, then drag a lecture PDF from Downloads straight to its card.

> [!IMPORTANT]
> **Move** is the initial mode. Switch to **Copy** in the menu bar to keep the original. Moving an item out of iCloud Drive affects your other synced devices. Try a disposable file first.

### Build and run

The deployment target is macOS 13.0. Build with Xcode 26 and the macOS 26 SDK. Cards use Liquid Glass on macOS 26 and a system material on earlier versions.

```bash
git clone https://github.com/ZaneZhao-1227/FileRoute.git
cd FileRoute
open FileRoute.xcodeproj
```

Choose **FileRoute → My Mac** and press <kbd>⌘</kbd> + <kbd>R</kbd>. Look for the folder icon in the menu bar. If Xcode requests signing information, check **Signing & Capabilities** for the app target.

### File your first item

The current interface is in Simplified Chinese.

1. Click the menu bar folder and choose **添加文件夹…** (Add folder). Pick a test destination. You can rename its label or reorder the list without changing the actual folder.
2. Choose **归档方式** (Mode) and select **移动** (Move) or **复制** (Copy). Hold <kbd>⌘</kbd> and drag a file in Finder. Check the destination path and action on the highlighted card.
3. Release the mouse before releasing <kbd>⌘</kbd>. Press <kbd>Esc</kbd> to cancel. If you release ⌘ early or drop outside a card, Finder may still handle the drag.

### Undo and troubleshoot

- **Undo a move.** Click the ring within four seconds or choose **撤销上次移动** from the menu. This restores the latest batch of moves in the current session. If access is missing, choose **撤销权限 → 授权原文件夹…**, select the original folder and retry.
- **Resolve a conflict.** Cancel or keep both copies with a numbered name. Undo skips an occupied original path or a detected change to the moved item.
- **Retry a batch.** Open **查看最近结果…** to inspect individual results. Choose **仅重试失败项** to retry failures without processing successful or skipped items again.
- **Check the destination.** Use **重新授权…** if a saved folder becomes inaccessible. If the panel does not appear, check that you have added a folder, Finder is active and only one copy of FileRoute is running.

Moves work within one volume. Use Copy across volumes. Download iCloud items and let them finish syncing first. Links, aliases, app packages and network volumes are unsupported. An unsupported child can cause a whole folder to be skipped.

Folder bookmarks, labels, order and mode are stored locally. Undo and retry history are session-only. Review the results before quitting. File identity and metadata checks cannot detect every concurrent edit.

<a id="dev"></a>
## 开发与测试 / Development

```bash
bash test-mac.sh
```

在 Mac 上从仓库根目录运行。脚本会检查 Swift 类型，在临时目录和独立的 UserDefaults 域中运行回归测试，然后进行无签名构建。

Run from the repository root on a Mac. The script type-checks the app, runs isolated storage and file-operation tests, then builds without signing. Test Finder gestures, sandbox permissions and iCloud behavior on a Mac separately.

| 入口 / Entry point | 职责 / Responsibility |
| --- | --- |
| [FileRouteApp.swift](Sources/App/FileRouteApp.swift) | 菜单栏入口 · Menu bar entry point |
| [FolderItem.swift](Sources/Models/FolderItem.swift) | 归档位置和状态 · Folder records and availability |
| [FileRouteMenu.swift](Sources/Views/FileRouteMenu.swift) | 菜单操作 · Menu actions |
| [FolderStore.swift](Sources/Folders/FolderStore.swift) | 位置管理 · Destination management |
| [DragMonitor.swift](Sources/Drag/DragMonitor.swift) | 手势与面板 · Drag detection and panel placement |
| [FileTransfer.swift](Sources/Transfers/FileTransfer.swift) | 文件操作 · File operations and conflict handling |
| [UndoService.swift](Sources/Transfers/UndoService.swift) | 撤销与授权 · Undo and folder access |
| [Regression.swift](Tests/Regression.swift) | 回归测试 · Regression tests |

<details>
<summary>源码阅读练习与旧工程迁移 / Code walkthrough and migration</summary>

### 练习一 · 跟踪一次添加

先找到 FileRouteMenu 的“添加文件夹”，跳到 FolderStore.chooseFolder，再查看 FolderAccess.bookmark 与 FolderStorage.save。留意自定义名称保存在记录里，真实文件夹名称不变。试着解释重启后顺序为什么不会丢失。

### 练习二 · 跟踪一次移动

从 DragMonitor.tick 开始，依次读 DropZone.performDragOperation、AppController.accept、batch、TransferService.transfer 和 FileTransfer.run。前半段处理界面和用户选择，文件操作在后台执行，结果回到 AppController。观察“跳过”和“失败”有什么区别，为什么只有失败项进入重试队列。

### 练习三 · 跟踪一次撤销

ToastPresenter 负责圆环、点击和提示窗口。AppController.undo 逐项调用 UndoService.restore。FileSnapshot 检查目标身份和元数据，FileTransfer.moveExclusive 负责避免覆盖。ScopedAccess 统一管理临时授权的获取与释放。撤销记录只在本次运行有效。

### 保留旧配置

当前工程的 Bundle Identifier 为 `Zane.FileRoute`。旧工程若使用其他 Bundle Identifier，请保留自己的标识、签名和权限。也可以在旧工程副本中移除原单文件入口的 Target Membership，将 Sources 下的六个分组加到应用 Target。Tests 不加入应用 Target。一个应用只留一个 @main。

同一标识和签名下运行的不同版本可能共用本机配置。保留旧源码并不等于备份配置。要做隔离测试，可在工程副本中使用临时标识并添加测试目录。不会自动迁移其他应用标识下的配置。

When upgrading an existing project, keep its bundle identifier, signing identity and entitlements to retain access to saved folders. Only include the app sources in the app target. The test runner has its own entry point.

</details>

<details>
<summary>Mac 手动验收清单 / Manual checks</summary>

- [ ] 添加 A、B，修改别名和顺序，退出重启后核对。清空后不重新导入旧列表。
- [ ] 普通拖动不触发。按住 ⌘ 拖入卡片，高亮和动作正确。松开 ⌘、Esc、卡片外释放时 FileRoute 不归档。
- [ ] 复制保留原件。移动后点击圆环只撤销一次。等待 4 秒后菜单仍可撤销。权限不足时从菜单授权原目录。
- [ ] 原位置已有同名项目或归档内容被编辑时拒绝撤销。批量失败时只重试失败项。
- [ ] 用临时 iCloud 项目验证同步提示和写回权限。验证登录启动和不同屏幕位置。

</details>

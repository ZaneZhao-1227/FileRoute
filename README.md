# FileRoute · 多文件重构版

在 Finder 按住 ⌘ 拖动文件，移到目标卡片上松开鼠标。第一次启动默认移动，可以在菜单栏切换为复制。撤销提示持续 4 秒，圆环消失后仍可从菜单撤销最近一批移动。

## 在 Mac 上打开

1. 先退出正在运行的旧版，避免两套拖放面板同时出现。将压缩包解压到新目录，保留原工程。
2. 在 Xcode 26 打开 FileRoute.xcodeproj，选择 FileRoute 和 My Mac，按 ⌘R。应用只显示在菜单栏。
3. 用两个临时文件夹和一份可丢弃的文本文件先测试复制，再测试移动和撤销。不要直接用重要的 iCloud 文件测试。

工程沿用上一份蓝色图标版的 local.FileRoute.Glass 和沙盒设置。旧工程若使用其他 Bundle Identifier，请保留自己的标识、签名和权限。也可以在旧工程副本中移除原单文件入口的 Target Membership，将 Sources 下的六个分组加到应用 Target。Tests 不加入应用 Target。一个应用只留一个 @main。

同一标识和签名下运行的不同版本可能共用本机配置。保留旧源码并不等于备份配置。要做隔离测试，可在工程副本中使用临时标识并添加测试目录。不会自动迁移其他应用标识下的配置。

## 从哪里读代码

| 分组 | 先看这个文件 | 作用 |
| --- | --- | --- |
| App | FileRouteApp.swift | 建立菜单栏入口，连接 AppController |
| Models | FolderItem.swift | 区分保存的目录记录和运行时可用状态 |
| Views | FileRouteMenu.swift | 查看每个菜单按钮会调用哪个方法 |
| Folders | FolderStore.swift | 管理添加、命名、去重、排序和打开 |
| Drag | DragMonitor.swift | 决定何时弹出面板，建立 DropZone |
| Transfers | FileTransfer.swift | 处理同名冲突、独占移动、复制和文件夹保护 |

### 练习一 · 跟踪一次添加

先找到 FileRouteMenu 的“添加文件夹”，跳到 FolderStore.chooseFolder，再查看 FolderAccess.bookmark 与 FolderStorage.save。留意自定义名称保存在记录里，真实文件夹名称不变。试着解释重启后顺序为什么不会丢失。

### 练习二 · 跟踪一次移动

从 DragMonitor.tick 开始，依次读 DropZone.performDragOperation、AppController.accept、batch、TransferService.transfer 和 FileTransfer.run。前半段处理界面和用户选择，文件操作在后台执行，结果回到 AppController。观察“跳过”和“失败”有什么区别，为什么只有失败项进入重试队列。

### 练习三 · 跟踪一次撤销

ToastPresenter 负责圆环、点击和提示窗口。AppController.undo 逐项调用 UndoService.restore。FileSnapshot 检查目标身份和元数据，FileTransfer.moveExclusive 负责避免覆盖。ScopedAccess 统一管理临时授权的获取与释放。撤销记录只在本次运行有效。

## 验证

在 Mac 终端进入本 README 所在目录，执行以下命令。

```bash
bash test-mac.sh
```

脚本先用 Swift 编译器检查所有应用源码，再用实际存储和文件操作代码测试迁移、排序、别名、重复 ID 拦截、复制、移动、冲突、撤销、子目录保护和文件夹变更，最后运行一次无签名的 Xcode 构建。测试使用随机临时目录及独立 UserDefaults 域，结束时清理测试数据。

本次交付环境只做了 Swift 语法树解析、脚本语法、Xcode 文件引用、图标和权限文件核对。还没有在 macOS 完成类型检查、构建和实机验收。

### 需要在 Mac 上手测

- [ ] 添加 A、B，修改别名和顺序，退出重启后核对。清空后不重新导入旧列表。
- [ ] 普通拖动不触发。按住 ⌘ 拖入卡片，高亮和动作正确。松开 ⌘、Esc、卡片外释放时 FileRoute 不归档。
- [ ] 复制保留原件。移动后点击圆环只撤销一次。等待 4 秒后菜单仍可撤销。权限不足时从菜单授权原目录。
- [ ] 原位置已有同名项目或归档内容被编辑时拒绝撤销。批量失败时只重试失败项。
- [ ] 用临时 iCloud 项目验证同步提示和写回权限。验证登录启动和不同屏幕位置。

## 使用限制

同卷移动。跨卷、链接、应用包和部分云端项目会跳过。移出 iCloud 同步目录会影响其他设备。文件身份和元数据检查无法识别所有并发改动。个别授权随签名或文件夹位置改变可能需要重建。

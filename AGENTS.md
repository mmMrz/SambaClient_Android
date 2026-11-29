# AGENTS.md — Android 项目 AI 协作规范

> 任何 AI 或新协作者在修改代码、文档、构建配置之前，**先完整阅读本文件**，再阅读 [README.md](README.md) 和对应源码。本文件描述当前真实状态与硬性约束，优先级高于通用习惯。
>
> 本项目与 Windows 版 `SambaClient` 是**两个独立仓库**。不要从 Windows 项目复制 Windows 专属实现（FFI、ShellExecute、WNet 等），也不要把两个项目的代码合并。

## 1. 项目定位

面向 Android 的轻量 Samba（SMB2/3）文件浏览器。应用自己建立 TCP 445 会话，不经过云端、不映射网络驱动器。

产品判断标准，按优先级：

1. **能连上、传得动**：连接、浏览、上传、下载链路稳定，错误提示是中文人话。
2. **单手好用**：主操作在拇指可达区域，层级浅，常用功能一眼可见。
3. **轻量**：依赖少、包体小、启动快；不为演示效果堆功能。
4. **好看但不花哨**：保持现有「墨蓝 + 琥珀」视觉语言，不引入第二套设计系统。

## 2. 当前功能边界（改动不得破坏）

已实现并视为稳定：

- SMB2/3 连接，支持匿名与账号密码；连接记录存 Android Keystore。
- 启动时自动连接最近一次成功使用的共享；用户主动「断开连接」后返回连接页**不会**立刻重连（`suppressAutoConnect`）。
- 最近连接列表：点击直接连接、删除记录。
- 目录浏览：面包屑任意层级跳转、返回上级、下拉刷新。
- 当前目录搜索、名称/时间/大小排序（目录恒在前）、列表/网格切换。
- NAS 容量：`statvfs` 查询已用/剩余；服务器不支持时自动隐藏，不影响浏览。
- 文件操作：图片/文本应用内预览、其他类型交给系统应用、下载到本机、重命名、删除（二次确认）。
- 上传多文件；下载单文件、多选或整目录（递归）。
- 长按多选、全选、批量下载/删除；传输进度与取消。
- 错误、空目录、搜索无结果、加载骨架等完整状态。

规划中但**尚未实现**的能力，不得在文档或回复里描述成已有功能：

- 系统「另存为」/ MediaStore 导出
- 视频内嵌播放
- 缩略图、断点续传、后台传输
- iOS / 桌面端

## 3. 架构与代码地图

单向依赖：`ui → state/browser_controller → data/* → util/*`。`data`、`util` 不得反向引用 UI。

| 路径 | 职责 | 关键类型 |
| --- | --- | --- |
| `lib/main.dart` | 读凭据后启动、系统栏、edge-to-edge | `main()` |
| `lib/app.dart` | `MaterialApp`、主题装配 | `SambaClientApp` |
| `lib/theme/app_theme.dart` | 颜色、字体、组件主题 | `AppColors`、`AppText`、`buildAppTheme()` |
| `lib/data/models.dart` | 领域模型 | `SmbEntry`、`SmbDiskUsage`、`SavedConnection`、`TransferProgress` |
| `lib/data/smb_service.dart` | 单个 `Smb2Pool` 封装、错误转译、下载路径 | `SmbService`、`SmbFailure` |
| `lib/data/connection_store.dart` | Keystore 中的连接记录 | `ConnectionStore` |
| `lib/state/browser_controller.dart` | 会话、目录、排序、多选、传输、自动连接 | `BrowserController` |
| `lib/ui/connect_page.dart` | 连接页、最近连接、自动恢复 | `ConnectPage` |
| `lib/ui/browser_page.dart` | 文件浏览、面包屑、操作面板、弹窗 | `BrowserPage` |
| `lib/ui/preview_page.dart` | 图片 / 文本预览 | `PreviewPage` |
| `lib/ui/widgets/*` | 背景、插画、列表行、容量条、通用组件 | — |
| `lib/util/format.dart` | 大小/日期格式化、共享路径工具 | `formatBytes`、`joinRemote`、`parentOf` |
| `lib/util/file_kind.dart` | 扩展名分组、图标与颜色 | `FileKind`、`canPreview` |
| `tool/preview_main.dart` | 无 NAS 的设计预览入口 | `_DemoController` |

## 4. 关键实现约定

### 4.1 路径

- 共享内路径统一用**正斜杠**，根目录是空字符串 `''`；不要混入反斜杠。
- 拼接/取父级/取文件名一律用 `util/format.dart` 的 `joinRemote` / `parentOf` / `baseNameOf`，不要手写字符串切片。
- 本地路径用 `package:path` 处理。

### 4.2 会话与自动连接

- 全应用只有一个 `SmbService`（单个 `Smb2Pool`），同一时刻只连一个共享；不要引入多会话并存。
- `BrowserController.init()` 在 `runApp` 之前读取连接记录；`ConnectPage` 首帧后调用 `autoConnect()`。
- `BrowserController.disconnect()` 会置 `suppressAutoConnect = true`；返回连接页时 `_tryAutoConnect` 必须尊重该标记，否则会出现「断开即重连」的 bug。
- 除 `connect` / `refresh` / 传输外，不要新增常驻轮询或后台定时任务。

### 4.3 错误与进度

- 底层异常必须在 `SmbService` / `BrowserController` 层转成中文 `SmbFailure`；UI 不直接展示 `Smb2Exception`。
- 连接页错误显示为表单内 `_ErrorBanner`；浏览页错误通过 `BrowserController.error` 由 `_syncErrors` 弹出 snackbar 后 `clearError()`。新增错误路径时保持这个模型，避免重复弹窗。
- **有可见等待的操作必须有反馈**：连接、上传、下载、递归下载、准备打开文件。进度来自真实 `onProgress`，禁止假进度。
- 瞬时操作（进目录、返回上级、点面包屑、刷新列表）不要加全屏 loading 或遮罩；顶部 1.5px 进度线是唯一允许的轻量反馈。
- 取消传输用 `Smb2CancelToken`；取消不应显示成错误。catch 中检查 `token.isCancelled`。

### 4.4 存储与安全

- 连接记录只用 `ConnectionStore`（`flutter_secure_storage`），**不得**改成明文 JSON / SharedPreferences。
- 不得把密码写入日志、错误提示、埋点或提交到仓库。
- 下载目录为 `getExternalStorageDirectory()/Downloads`；重名自动加 `(1)`。不要把下载改到需要存储权限的公共目录，除非同时实现 MediaStore / SAF。
- 预览上限：图片 30 MB、文本 2 MB（`BrowserController.loadPreview`）。超出时提示先下载，不要静默截断。

### 4.5 Android 构建约束

- `minSdk = 24`：`dart_smb2` 自带的 Android 原生库按 API 24 编译，**不能降低**。
- 主 Manifest 必须保留 `<uses-permission android:name="android.permission.INTERNET"/>`。
- `android/gradle.properties` 中的 `kotlin.incremental=false` 是为了绕过本机杀毒软件锁定 Kotlin 增量缓存导致的构建失败，**不要删除**；CI 上保留也无副作用。
- 启动主题已改为深色（`LaunchTheme` / `NormalTheme` + `@color/samba_bg`），避免白屏闪烁。
- 应用图标由 `flutter_launcher_icons` 从 `assets/app_icon/icon.png` 生成；改图标后运行 `dart run flutter_launcher_icons`，不要手改 mipmap。
- 发布包目前使用调试签名（Flutter 模板默认），这是已知限制，不要声称已具备上架签名。

## 5. 设计系统（修改 UI 前必读）

- 调色板在 `AppColors`：背景 `#080B10`，表面 `#121A24`，主强调琥珀 `#F2B65A`，辅助青 `#59D2C4`；危险色 `#F0786F`。
- 字体：正文跟随系统；技术信息（尺寸、时间、容量、路径）用 `AppText.mono`（monospace + 字距）。不要引入在线字体或第二种正文字体。
- 图标：Material Rounded；文件类型颜色统一由 `tintFor` 决定，不要在页面里另起一套。
- 间距节奏以 4 的倍数为主；页面横向主 padding 为 22（连接页）/ 14（浏览页）。
- 动效克制：页面淡入、选中过渡、脉冲状态点、骨架；不要加夸张的弹簧或长动画。
- 所有文案中文；术语统一：服务器、共享、用户名、密码、上传、下载、重命名、删除、根目录、容量。

## 6. 开发与验证命令

```bash
flutter pub get
flutter analyze          # 目标：0 error；info 允许，但不得新增（见下）
flutter test             # 必须全绿
flutter build apk --release --split-per-abi
```

- 本机 `flutter analyze` 会因以下两类 info 以退出码 1 结束，这是**已知且可接受**的：
  1. `package:flutter/material.dart` 的弃用提示（当前工具链要求 `material_ui`，但项目暂不迁移）；
  2. `unnecessary_underscores` / `use_null_aware_elements` 风格提示。
  修复其他任何 error / warning 后再交付。
- 模拟器构建用 `--target-platform android-x64`；真机安装用 `arm64-v8a`。
- 没有真机时可用设计预览：`flutter run -t tool/preview_main.dart`。
- 不要提交 `build/`、`.dart_tool/`、APK 或本地截图；`docs/screenshots/` 是文档资源，可以提交。

## 7. 分支、CI 与发布

- 分支：`dev`（默认开发）、`test`（验收）、`release`（稳定线）。
- CI：`.github/workflows/android-release.yml`
  - 任意分支 push / PR / 手动触发：`pub get` → `analyze`（不因 info 失败）→ `test` → 构建三种 ABI APK → 上传 Artifacts（30 天）。
  - 推送 `v*` 标签：额外创建 GitHub Release，附三个 APK。
- 发布步骤：

```bash
# 1. 同步版本号（pubspec.yaml 的 version）
# 2. 提交并推送
git push origin dev
# 3. 打标签并推送
git tag v0.1.0
git push origin v0.1.0
```

- 标签必须小写 `v` 开头；必须与 `pubspec.yaml` 的版本语义一致。

## 8. 红线（禁止事项）

- 禁止把项目改成跨平台兼容层，或加入 Windows/桌面/Web 专属代码。
- 禁止引入 Riverpod / Bloc / GetX / Provider 等状态框架；继续用 `ChangeNotifier`。
- 禁止绕开 `dart_smb2` 改用其他 SMB 实现、系统文件选择器的 SAF 路径或第三方文件管理器。
- 禁止降低 `minSdk`、删除网络权限、关闭 `kotlin.incremental=false`。
- 禁止把密码明文落盘或打日志。
- 禁止为瞬时操作加 loading 遮罩。
- 禁止在未实现前把规划功能写进 README / 回复。
- 禁止提交真实 NAS 地址、账号、密码、个人截图（`docs/screenshots` 使用模拟数据）。
- 禁止无说明地升级 `dart_smb2` 主版本或改动 SMB 原生库来源。

## 9. 改动交付格式

每次改动结束，说明四件事：

1. **改了什么**：文件与行为。
2. **为什么改**：对应的产品原则或问题。
3. **影响范围**：连接、浏览、传输、UI、构建配置是否受影响。
4. **验证结果**：`flutter analyze` / `flutter test` / APK 构建结论；未验证的部分要明确写出。

如果改动涉及新的依赖或原生配置，额外说明用途、体积影响和回滚方式。

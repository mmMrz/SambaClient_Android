# Samba Client for Android

面向 Android 的轻量 Samba（SMB2/3）文件浏览器，使用 Flutter 构建。应用自行建立 SMB 会话，通过 TCP 445 直连 NAS，不经过云端、不映射网络驱动器。

与 Windows 版 [SambaClient](https://github.com/mmMrz/SambaClient) 是**两个独立项目**，不共享代码。

[![Build Android Release](https://github.com/mmMrz/SambaClient_Android/actions/workflows/android-release.yml/badge.svg?branch=dev)](https://github.com/mmMrz/SambaClient_Android/actions/workflows/android-release.yml)

## 功能

- 连接 SMB2/3 共享，支持匿名和账号密码登录
- 保存连接记录，**下次启动自动连接上一次的共享**
- 目录浏览、面包屑跳转、返回上级、下拉刷新
- 当前目录搜索、按名称 / 时间 / 大小排序
- 列表与网格两种浏览模式
- NAS 已用 / 剩余空间显示
- 图片、文本应用内预览；其他类型交给系统应用打开
- 上传多个文件、下载文件或整个文件夹（递归）
- 新建文件夹、重命名、删除（二次确认）
- 长按多选，批量下载 / 删除
- 传输进度与取消
- 深色启动屏、自适应图标、错误 / 空目录 / 加载骨架等完整状态

## 界面

| 连接 | 文件列表 |
| --- | --- |
| ![连接页](docs/screenshots/connect.png) | ![文件列表](docs/screenshots/files-list.png) |

| 网格视图 | 操作面板 |
| --- | --- |
| ![网格视图](docs/screenshots/files-grid.png) | ![操作面板](docs/screenshots/actions.png) |

设计语言是「墨蓝 + 琥珀」的夜间作业台：深墨背景、等宽字体标注尺寸与容量、克制的琥珀色强调。所有插画与背景均由 `CustomPainter` 绘制，不依赖图片资源。

## 技术栈

- **平台**：Android 7.0（API 24）及以上，仅面向手机 / 平板
- **框架**：Flutter 3.50.1 / Dart 3.14
- **SMB**：`dart_smb2` 0.5.0（底层 libsmb2，SMB 2.0–3.1，自带 Android `.so`）
- **状态管理**：标准 `ChangeNotifier`，未引入 Riverpod / Bloc / Provider
- **凭据存储**：`flutter_secure_storage`（Android Keystore）
- **文件选择**：`file_picker`；系统打开：`open_filex`；路径：`path_provider` + `path`

## 项目结构

```text
lib/
├── main.dart                  # 入口：读凭据、设置系统栏、启动
├── app.dart                   # MaterialApp 与主题装配
├── theme/app_theme.dart       # 颜色、字体、组件主题
├── data/
│   ├── models.dart            # SmbEntry / SmbDiskUsage / SavedConnection
│   ├── smb_service.dart       # dart_smb2 封装、路径、容量、错误转译
│   └── connection_store.dart  # Keystore 中的连接记录
├── state/browser_controller.dart  # 会话、目录、排序、多选、传输
├── ui/
│   ├── connect_page.dart      # 连接页（含自动重连）
│   ├── browser_page.dart      # 文件浏览器、面包屑、操作与弹窗
│   ├── preview_page.dart      # 图片 / 文本预览
│   └── widgets/               # 背景、插画、列表、容量条等
└── util/                      # 格式化与文件类型判断
tool/preview_main.dart         # 设计预览入口（模拟数据，不进入正式包）
test/widget_test.dart          # 格式化与文件行渲染测试
```

## 环境要求

- Flutter 3.50.1（stable）
- JDK 17
- Android SDK Platform 34+、Build Tools
- 手机与 NAS 之间 TCP 445 可达

```bash
flutter doctor -v
flutter devices
```

## 运行与构建

```bash
flutter pub get
flutter run -d <device-id>
```

构建发布包（按 ABI 拆分，推荐）：

```bash
flutter build apk --release --split-per-abi
```

产物位于 `build/app/outputs/flutter-apk/`：

- `app-arm64-v8a-release.apk`：绝大多数手机
- `app-armeabi-v7a-release.apk`：老设备
- `app-x86_64-release.apk`：模拟器

查看界面设计（不连接 NAS）：

```bash
flutter run -t tool/preview_main.dart
```

首次构建时 `dart_smb2` 的构建钩子需要联网下载 Android 原生库；网络受限时可配置 `hooks.user_defines` 指向本地 `.so`。

## 分支与发布

| 分支 | 用途 |
| --- | --- |
| `dev` | 日常开发，默认分支 |
| `test` | 测试 / 验收 |
| `release` | 稳定发布线 |

- 任意分支 push 或手动触发：CI 执行分析、测试、构建，产物在 Actions 的 Artifacts 中保留 30 天。
- 推送 `v*` 标签：自动创建 GitHub Release，并附加三个 ABI 的 APK。

```bash
git tag v0.1.0
git push origin v0.1.0
```

发布前请同步修改 `pubspec.yaml` 的 `version`，使文件名与标签一致。

> 当前 Release 包使用调试签名，可直接安装体验，但上架应用商店前需要配置正式签名。

## 数据与安全

- 连接记录（含密码）保存在 Android Keystore 支持的加密存储中，仅在设备本地。
- 应用运行期间 SMB 会话只保存在内存，退出即断开。
- 下载文件保存在应用专属目录 `Android/data/<包名>/files/Downloads`，不需要存储权限。
- 不在日志中输出密码；不要提交真实服务器地址或凭据。

## 已知限制

- 下载暂未接入系统「另存为」，文件位于应用专属 Downloads 目录，可通过系统应用打开。
- 预览仅支持图片与常见文本；视频、Office、压缩包等交给系统应用。
- 部分网络会屏蔽 445 端口，需自行确认局域网策略。
- 应用仅支持 Android，暂无 iOS 版本。

## 协作

给 AI 或新协作者的开发规范、架构约束与验证要求见 [AGENTS.md](AGENTS.md)；视觉 token、组件规格与动效规范见 [DESIGN.md](DESIGN.md)。开始改动前请先阅读这两份文件，结构、命令或设计变更时同步更新。

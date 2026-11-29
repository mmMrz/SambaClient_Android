# AGENTS.md — Samba Client for Android

> 写给 AI 编程助手的项目规范。**动手前先读完**，再读 [README.md](README.md) 与 [DESIGN.md](DESIGN.md)。
> 文档与代码冲突时，以代码为准，并在同一次提交中修正文档。
> 本项目与 Windows 版 `SambaClient` 是两个独立仓库，**不共享代码**。

## 0. 一句话

Android 专用的 Flutter SMB2/3 文件浏览器。应用通过 TCP 445 自行建立 SMB 会话直连 NAS，不经过云端、不映射网络驱动器。

产品判断优先级：**连得上、传得动 > 单手好用 > 轻量 > 好看但不花哨**。

## 1. 技术栈（版本必须一致）

- 平台：Android 7.0（API 24）及以上，仅手机 / 平板
- 框架：Flutter 3.50.1（stable）/ Dart 3.14
- 包管理：`flutter pub`（禁止 npm / yarn / pnpm 命令）
- SMB：`dart_smb2` 0.5.0（libsmb2，SMB 2.0–3.1，自带 Android `.so`）
- 状态：Flutter 原生 `ChangeNotifier`，**不引入** Riverpod / Bloc / GetX / Provider
- 凭据：`flutter_secure_storage`（Android Keystore）
- 文件：`file_picker` / `open_filex` / `path_provider` / `path`
- 测试：`flutter_test`
- CI：GitHub Actions，`ubuntu-latest` + JDK 17 + Flutter 3.50.1

## 2. 目录结构

```text
lib/
├── main.dart                  # 入口：读凭据、系统栏、启动
├── app.dart                   # MaterialApp 与主题装配
├── theme/app_theme.dart       # 颜色、字体、组件主题（设计 token 唯一来源）
├── data/
│   ├── models.dart            # SmbEntry / SmbDiskUsage / SavedConnection / TransferProgress
│   ├── smb_service.dart       # Smb2Pool 封装、错误转译、下载路径
│   └── connection_store.dart  # Keystore 中的连接记录
├── state/browser_controller.dart  # 会话、目录、排序、多选、传输、自动连接
├── ui/
│   ├── connect_page.dart      # 连接页、最近连接、自动恢复
│   ├── browser_page.dart      # 浏览、面包屑、操作面板、弹窗
│   ├── preview_page.dart      # 图片 / 文本预览
│   └── widgets/               # 背景、插画、列表行、容量条、通用组件
└── util/                      # 格式化、路径工具、文件类型
tool/preview_main.dart         # 无 NAS 的设计预览入口（模拟数据）
test/widget_test.dart          # 格式化与文件行渲染测试
docs/screenshots/              # README 用截图（模拟数据）
.github/workflows/android-release.yml
```

- Never 手改 `build/`、`.dart_tool/`、`android/.gradle/`、`android/app/src/main/res/mipmap-*`。
- 图标由 `flutter_launcher_icons` 从 `assets/app_icon/icon.png` 生成，改图后运行 `dart run flutter_launcher_icons`。

## 3. 构建与验证命令

```bash
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings   # CI 同款，必须 0 error
flutter test                                           # 必须全绿
flutter build apk --release --split-per-abi            # arm64 / armv7 / x86_64
flutter run -t tool/preview_main.dart                  # 无 NAS 看界面
```

- 模拟器构建加 `--target-platform android-x64`；真机用 `arm64-v8a`。
- 本机 `flutter analyze` 会因两类**已知 infos** 以退出码 1 结束：`material.dart` 弃用提示、`unnecessary_underscores` / `use_null_aware_elements`。修复其他任何 error / warning 才算完成。
- 首次构建时 `dart_smb2` 钩子会联网下载 Android 原生库；网络受限时配置 `hooks.user_defines` 指向本地 `.so`。
- CI 会执行上面同款 analyze / test / build；改命令必须同步本文件、README 和 workflow。

## 4. 架构与实现约束

- 依赖方向：`ui → state/browser_controller → data/* → util/*`。`data`、`util` 禁止反向引用 UI。
- 全应用只有一个 `SmbService`（单个 `Smb2Pool`），同一时刻只连一个共享；禁止多会话并存。
- 共享路径统一用**正斜杠**，根目录为 `''`；拼接/取父级/取文件名只用 `joinRemote` / `parentOf` / `baseNameOf`，不要手写切片。
- 启动自动连接：`BrowserController.init()` 在 `runApp` 前读记录 → `ConnectPage` 首帧后 `autoConnect()`。用户主动断开后 `disconnect()` 会置 `suppressAutoConnect`，返回连接页**不得**立刻重连。
- 错误必须由 `SmbService` / `BrowserController` 转成中文 `SmbFailure`，UI 不展示原始 `Smb2Exception`。
- 错误展示：连接页用表单内 `_ErrorBanner`；浏览页由 `_syncErrors` 弹 snackbar 后 `clearError()`。新增错误路径必须沿用，避免重复弹窗。
- 有等待的操作必须有真实进度（连接、上传、下载、递归下载、准备打开）；进度来自 `onProgress`，禁止假进度。
- 瞬时操作（进目录、返回上级、点面包屑、刷新）不加全屏 loading 或遮罩，只允许顶部 1.5px 进度线。
- 取消传输使用 `Smb2CancelToken`；取消不是错误，catch 中先判 `token.isCancelled`。
- 连接记录只能走 `ConnectionStore`（Keystore）；密码不得落日志、错误提示或提交。
- 下载目录为 `getExternalStorageDirectory()/Downloads`，重名自动加 `(1)`；不要改到需要存储权限的公共目录。
- 预览上限：图片 30 MB、文本 2 MB；超出时提示先下载。
- 用户可见文案统一中文；代码注释保持英文（与现有代码一致）。

## 5. 编码风格与命名

- 遵循 `flutter_lints`；能用 `const` 就用 `const`。
- 文件 snake_case；类/枚举 PascalCase；私有 Widget 用 `_Xxx`；方法/变量 camelCase。
- 导入顺序：`dart:` → `package:flutter/*` → 其他 package → 相对路径。
- UI 颜色、字体、圆角、按钮主题只能取自 `AppColors` / `AppText` / `buildAppTheme()`；业务代码不写死十六进制颜色。
- 异步代码：`await` 后使用 `BuildContext` 前必须判断 `mounted`；`TextEditingController` / `AnimationController` / `ScrollController` 必须 dispose。
- 异常：不得空 catch 吞错；唯一允许静默的是连接关闭 / Socket 释放，并需注释说明。
- 测试：纯函数（`util/`）优先单测；控制器逻辑难测时至少覆盖格式化、路径、排序等无插件依赖部分。

**提交规范**（新提交开始执行）

- 格式：`type(scope): 中文摘要`，如 `fix(smb): 修复二级目录面包屑跳转`。
- 类型：`feat` / `fix` / `docs` / `style` / `refactor` / `test` / `chore` / `ci`。
- 一个提交只做一件事；不提交 APK、`build/`、`.dart_tool/`、本地截图或凭据。

## 6. Never 规则（可判定）

- Never 修改 `build/`、`.dart_tool/`、`android/.gradle/`、生成的 mipmap。
- Never 降低 `minSdk`（必须保持 24），Never 删除 `INTERNET` 权限。
- Never 删除 `android/gradle.properties` 中的 `kotlin.incremental=false`（本机杀毒锁缓存会导致插件编译失败）。
- Never 绕开 `SmbService` 直接持有或新建 `Smb2Pool`。
- Never 把共享路径改成反斜杠或手写字符串切片。
- Never 让“主动断开”触发自动重连。
- Never 把密码明文落盘、写日志、写测试夹具或提交到仓库。
- Never 在 UI 直接捕获并展示 `Smb2Exception`。
- Never 为瞬时操作加全屏 loading / 遮罩。
- Never 引入新的状态管理框架、HTTP 客户端或第二套 SMB 实现。
- Never 在业务代码硬编码颜色；Never 引入在线字体或第二种正文字体。
- Never 在 `await` 之后不判 `mounted` 就使用 `context`。
- Never 在未实现前把规划功能写进 README / 回复 / 注释。
- Never 修改 `.github/workflows/`、依赖或原生配置后不更新 README / 本文件。
- Never 使用 `git stash` 或切换分支（多 Agent 并发安全）。

## 7. Git、CI 与发布

- 分支：`dev`（默认开发）、`test`（验收）、`release`（稳定线）。
- CI（[workflow](.github/workflows/android-release.yml)）：
  - push / PR / 手动：`pub get` → analyze → test → 构建三种 ABI → 上传 Artifacts（30 天）。
  - 推送 `v*` 标签：创建 GitHub Release，附三个 APK。
- 发布：先改 `pubspec.yaml` 的 `version` 并推送，再打标签：

```bash
git tag v0.1.0
git push origin v0.1.0
```

- Release 包当前为**调试签名**，可安装但不可上架；不要声称已具备正式签名。
- 多 Agent：只提交自己改的文件；改依赖、CI、原生配置前先与用户确认；不切换分支、不 stash。

## 8. 改哪里（常见任务索引）

| 任务 | 入口 |
| --- | --- |
| 新增文件类型 / 图标颜色 | `lib/util/file_kind.dart` |
| 改主题 / 配色 / 字体 | `lib/theme/app_theme.dart` + `DESIGN.md` |
| 新增 SMB 操作 | `lib/data/smb_service.dart` → `browser_controller.dart` → UI |
| 改自动连接 / 连接记录 | `browser_controller.dart` + `connect_page.dart` |
| 改文件列表 / 多选 / 弹窗 | `browser_page.dart` + `ui/widgets/file_views.dart` |
| 改下载 / 上传 / 进度 | `browser_controller.dart` + `smb_service.dart` |
| 改 CI / 发版 | `.github/workflows/android-release.yml` + README + 本文件 |

## 9. 已知限制（不要假装已支持）

- 下载未接入系统「另存为」/ MediaStore，文件在应用专属 `Downloads`。
- 预览仅图片与常见文本；视频、Office、压缩包交给系统应用。
- 无断点续传、无后台传输、无缩略图、无 iOS / 桌面端。
- 无真机端到端测试；SMB 链路与 PC 版共用 `dart_smb2 0.5.0`。
- 部分网络屏蔽 445 端口，属环境问题。

## 10. AI 快速指令

| 指令 | 期望动作 |
| --- | --- |
| `分析项目规范` | 扫描 `lib/`，对比本文件与 DESIGN.md，只报告偏差，不改代码 |
| `CR 本次改动` | 检查 Never 规则、`mounted`/dispose、错误与进度、设计 token，并运行 analyze + test |
| `发布预检` | 校验 `pubspec.yaml` 版本与标签一致，跑 analyze/test/build，列出签名与产物 |
| `补测试` | 优先覆盖 `util/` 与无插件依赖的控制器逻辑，不引入 mock 框架 |
| `更新文档` | 结构/命令/设计变更时同步 README、AGENTS.md、DESIGN.md |

## 11. 交付格式

每次改动结束说明四件事：

1. 改了什么（文件 + 行为）。
2. 为什么改（对应产品原则或问题）。
3. 影响范围（连接 / 浏览 / 传输 / UI / 构建）。
4. 验证结果（analyze / test / APK）；未验证部分明确写出。

涉及新依赖或原生配置时，补充用途、体积影响与回滚方式。

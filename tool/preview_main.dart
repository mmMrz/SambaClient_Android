// Design preview harness: renders the browser with mock data so the layout can
// be inspected without a reachable NAS. Not referenced by lib/main.dart, so it
// is never part of a release build.
//
//   flutter run -t tool/preview_main.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:samba_client_android/data/models.dart';
import 'package:samba_client_android/state/browser_controller.dart';
import 'package:samba_client_android/theme/app_theme.dart';
import 'package:samba_client_android/ui/browser_page.dart';

class _DemoController extends BrowserController {
  _DemoController() {
    host = '192.168.1.20';
    share = 'Media';
    username = 'agnes';
    currentPath = '壁纸/自然风光';
    diskUsage = const SmbDiskUsage(
      totalBytes: 4 * 1024 * 1024 * 1024 * 1024,
      freeBytes: 2950 * 1024 * 1024 * 1024,
    );
  }

  final List<SmbEntry> _demo = [
    SmbEntry(
      name: '城市夜景',
      path: '壁纸/自然风光/城市夜景',
      isDirectory: true,
      modified: DateTime(2026, 11, 26, 21, 10),
    ),
    SmbEntry(
      name: '海岸线',
      path: '壁纸/自然风光/海岸线',
      isDirectory: true,
      modified: DateTime(2026, 11, 20, 9, 4),
    ),
    SmbEntry(
      name: 'DSC_4821.jpg',
      path: '壁纸/自然风光/DSC_4821.jpg',
      isDirectory: false,
      size: 8 * 1024 * 1024,
      modified: DateTime(2026, 11, 28, 18, 22),
    ),
    SmbEntry(
      name: '晨雾山谷.jpg',
      path: '壁纸/自然风光/晨雾山谷.jpg',
      isDirectory: false,
      size: 12 * 1024 * 1024,
      modified: DateTime(2026, 11, 27, 7, 5),
    ),
    SmbEntry(
      name: '航拍合集.mp4',
      path: '壁纸/自然风光/航拍合集.mp4',
      isDirectory: false,
      size: 1 * 1024 * 1024 * 1024 + 320 * 1024 * 1024,
      modified: DateTime(2026, 11, 18, 14, 40),
    ),
    SmbEntry(
      name: '整理清单.txt',
      path: '壁纸/自然风光/整理清单.txt',
      isDirectory: false,
      size: 3 * 1024,
      modified: DateTime(2026, 11, 15, 10, 12),
    ),
    SmbEntry(
      name: 'lightroom预设.zip',
      path: '壁纸/自然风光/lightroom预设.zip',
      isDirectory: false,
      size: 42 * 1024 * 1024,
      modified: DateTime(2026, 10, 30, 22, 0),
    ),
  ];

  @override
  List<SmbEntry> get entries => _demo;

  @override
  List<SmbEntry> get visibleEntries => _demo;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      themeMode: ThemeMode.dark,
      home: BrowserPage(controller: _DemoController()),
    ),
  );
}

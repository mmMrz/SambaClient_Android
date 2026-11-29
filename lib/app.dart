import 'package:flutter/material.dart';

import 'state/browser_controller.dart';
import 'theme/app_theme.dart';
import 'ui/connect_page.dart';

class SambaClientApp extends StatelessWidget {
  const SambaClientApp({super.key, required this.controller});

  final BrowserController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Samba Client',
      debugShowCheckedModeBanner: false,
      color: AppColors.bg,
      theme: buildAppTheme(),
      themeMode: ThemeMode.dark,
      home: ConnectPage(controller: controller),
    );
  }
}

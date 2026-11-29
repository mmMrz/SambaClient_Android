import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../state/browser_controller.dart';
import '../theme/app_theme.dart';
import 'browser_page.dart';
import 'widgets/ambient_background.dart';
import 'widgets/common.dart';
import 'widgets/illustrations.dart';

class ConnectPage extends StatefulWidget {
  const ConnectPage({super.key, required this.controller});

  final BrowserController controller;

  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  final _host = TextEditingController();
  final _share = TextEditingController();
  final _user = TextEditingController();
  final _password = TextEditingController();

  bool _remember = true;
  bool _obscure = true;
  bool _restoring = false;
  bool _autoStarted = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.controller.saved;
    if (saved.isNotEmpty) {
      final last = saved.first;
      _host.text = last.host;
      _share.text = last.share;
      _user.text = last.username;
      _password.text = last.password;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryAutoConnect());
  }

  Future<void> _tryAutoConnect() async {
    if (_autoStarted) return;
    _autoStarted = true;
    if (widget.controller.suppressAutoConnect) return;
    if (widget.controller.saved.isEmpty) return;
    setState(() => _restoring = true);
    final ok = await widget.controller.autoConnect();
    if (!mounted) return;
    setState(() => _restoring = false);
    if (ok) _openBrowser();
  }

  Future<void> _submit({SavedConnection? preset}) async {
    FocusScope.of(context).unfocus();
    final host = preset?.host ?? _host.text;
    final share = preset?.share ?? _share.text;
    final user = preset?.username ?? _user.text;
    final password = preset?.password ?? _password.text;

    _host.text = host;
    _share.text = share;
    _user.text = user;
    _password.text = password;

    HapticFeedback.lightImpact();
    final ok = await widget.controller.connect(
      host: host,
      share: share,
      username: user,
      password: password,
      remember: _remember,
    );
    if (!mounted) return;
    if (ok) {
      _openBrowser();
    } else if (widget.controller.error != null) {
      showAppSnack(context, widget.controller.error!, error: true);
    }
  }

  void _openBrowser() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 460),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (_, __, ___) =>
            BrowserPage(controller: widget.controller),
        transitionsBuilder: (_, animation, __, child) {
          final curved =
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.035),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _host.dispose();
    _share.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: AppColors.bg,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.bg,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: AppColors.bg,
        body: AmbientBackground(
          child: SafeArea(
            child: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: ListenableBuilder(
                listenable: widget.controller,
                builder: (context, _) => Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Header(
                                  connected: widget.controller.isConnected,
                                ),
                                const SizedBox(height: 30),
                                _Intro(restoring: _restoring),
                                const SizedBox(height: 26),
                                _buildForm(context),
                                if (widget.controller.saved.isNotEmpty) ...[
                                  const SizedBox(height: 30),
                                  _buildRecents(context),
                                ],
                                const SizedBox(height: 26),
                                _Footer(version: '0.1.0'),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    _ConnectBar(
                      connecting: widget.controller.connecting,
                      restoring: _restoring,
                      onPressed: () => _submit(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final connecting = widget.controller.connecting;
    final error = widget.controller.error;
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '连接到共享',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: AppColors.line),
                ),
                child: Text(
                  'SMB 445',
                  style: AppText.mono.copyWith(fontSize: 10),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Field(
            controller: _host,
            label: '服务器地址',
            hint: '192.168.1.10 或 nas.local',
            icon: Icons.dns_outlined,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.next,
            enabled: !connecting,
          ),
          const SizedBox(height: 12),
          _Field(
            controller: _share,
            label: '共享名称',
            hint: 'public',
            icon: Icons.folder_shared_outlined,
            textInputAction: TextInputAction.next,
            enabled: !connecting,
          ),
          const SizedBox(height: 12),
          _Field(
            controller: _user,
            label: '用户名（可选）',
            hint: '留空则匿名连接',
            icon: Icons.person_outline_rounded,
            textInputAction: TextInputAction.next,
            enabled: !connecting,
          ),
          const SizedBox(height: 12),
          _Field(
            controller: _password,
            label: '密码（可选）',
            hint: '••••••••',
            icon: Icons.lock_outline_rounded,
            obscure: _obscure,
            enabled: !connecting,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => connecting ? null : _submit(),
            trailing: IconButton(
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 19,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  '保存后下次启动自动连接这个共享',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.muted.withValues(alpha: 0.9),
                  ),
                ),
              ),
              Switch.adaptive(
                value: _remember,
                onChanged: connecting
                    ? null
                    : (value) => setState(() => _remember = value),
              ),
            ],
          ),
          if (_restoring) ...[
            const SizedBox(height: 8),
            _RestoreNotice(
              label:
                  '正在恢复上次连接 · ${widget.controller.saved.first.label}',
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 10),
            _ErrorBanner(message: error),
          ],
        ],
      ),
    );
  }

  Widget _buildRecents(BuildContext context) {
    final saved = widget.controller.saved;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(
          title: '最近连接',
          trailing: Text(
            '${saved.length}',
            style: AppText.mono,
          ),
        ),
        const SizedBox(height: 12),
        for (final connection in saved.take(4))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _RecentTile(
              connection: connection,
              onTap: widget.controller.connecting
                  ? null
                  : () => _submit(preset: connection),
              onForget: () => widget.controller.forget(connection),
            ),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.connected});

  final bool connected;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 12,
          height: 12,
          margin: const EdgeInsets.only(top: 4, right: 10),
          decoration: BoxDecoration(
            color: AppColors.amber,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('SMB / ANDROID'),
              const SizedBox(height: 6),
              Text(
                'Samba Client',
                style: AppText.monoStrong.copyWith(
                  fontSize: 13,
                  letterSpacing: 1.4,
                  color: AppColors.textSoft,
                ),
              ),
            ],
          ),
        ),
        NasGlyph(size: 86, connected: connected),
      ],
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.restoring});

  final bool restoring;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '私人文件，\n就在手边。',
          style: Theme.of(context).textTheme.displayLarge,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            StatusDot(
              color: restoring ? AppColors.amber : AppColors.teal,
              pulsing: restoring,
              size: 6,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                restoring ? '正在恢复上次共享…' : 'SMB2/3 直连 NAS · 不经过云端',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.muted,
                    ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboardType,
    this.textInputAction,
    this.obscure = false,
    this.enabled = true,
    this.trailing,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscure;
  final bool enabled;
  final Widget? trailing;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
            color: AppColors.textSoft.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: enabled,
          obscureText: obscure,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          style: const TextStyle(fontSize: 14.5, color: AppColors.text),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, size: 19),
            suffixIcon: trailing,
            isDense: true,
          ),
        ),
      ],
    );
  }
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({
    required this.connection,
    required this.onTap,
    required this.onForget,
  });

  final SavedConnection connection;
  final VoidCallback? onTap;
  final VoidCallback onForget;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line),
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              const IconBadge(
                icon: Icons.dns_rounded,
                color: AppColors.teal,
                size: 40,
                radius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      connection.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      connection.accountLabel,
                      style: AppText.mono,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onForget,
                tooltip: '移除记录',
                icon: const Icon(Icons.close_rounded, size: 17),
                color: AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RestoreNotice extends StatelessWidget {
  const _RestoreNotice({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 1.6),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.mono.copyWith(color: AppColors.textSoft),
          ),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 18, color: AppColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: AppColors.danger.withValues(alpha: 0.95),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectBar extends StatelessWidget {
  const _ConnectBar({
    required this.connecting,
    required this.restoring,
    required this.onPressed,
  });

  final bool connecting;
  final bool restoring;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 12),
      decoration: const BoxDecoration(
        color: AppColors.bg,
        border: Border(top: BorderSide(color: AppColors.lineSoft)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: connecting ? null : onPressed,
              child: connecting
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.amberInk,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(restoring ? '正在恢复连接…' : '正在连接…'),
                      ],
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('连接共享'),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, size: 19),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.version});

  final String version;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text('SMB2 / SMB3 · LAN ONLY', style: AppText.mono),
        const Spacer(),
        Text('v$version', style: AppText.mono),
      ],
    );
  }
}

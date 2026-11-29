import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../state/browser_controller.dart';
import '../theme/app_theme.dart';
import '../util/file_kind.dart';
import '../util/format.dart';
import 'widgets/ambient_background.dart';
import 'widgets/common.dart';

/// In-app preview for images and text files. Everything is read over SMB; no
/// thumbnail cache is written to disk for private shares.
class PreviewPage extends StatefulWidget {
  const PreviewPage({
    super.key,
    required this.controller,
    required this.entry,
  });

  final BrowserController controller;
  final SmbEntry entry;

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  late Future<PreviewPayload> _payload;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    _payload = widget.controller.loadPreview(widget.entry);
  }

  Future<void> _download() async {
    setState(() => _downloading = true);
    final path = await widget.controller.downloadEntries([widget.entry]);
    if (!mounted) return;
    setState(() => _downloading = false);
    if (path != null) {
      showAppSnack(context, '已保存到 $path');
    } else if (widget.controller.error != null) {
      showAppSnack(context, widget.controller.error!, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = fileKindOf(widget.entry.name, isDirectory: false);
    final tint = tintFor(kind);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: AmbientBackground(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close_rounded),
                        tooltip: '关闭',
                      ),
                      IconBadge(
                        icon: iconFor(kind),
                        color: tint,
                        size: 36,
                        radius: 11,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.entry.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${labelFor(kind)} · ${formatBytes(widget.entry.size)}',
                              style: AppText.mono.copyWith(fontSize: 10.5),
                            ),
                          ],
                        ),
                      ),
                      if (_downloading)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else
                        IconButton(
                          onPressed: _download,
                          icon: const Icon(Icons.download_rounded),
                          tooltip: '下载到本机',
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: FutureBuilder<PreviewPayload>(
                    future: _payload,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return _PreviewError(
                          message: snapshot.error.toString(),
                          onRetry: () => setState(
                            () => _payload =
                                widget.controller.loadPreview(widget.entry),
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const _PreviewLoading();
                      }
                      final payload = snapshot.data!;
                      if (payload.bytes != null) {
                        return _ImageViewer(bytes: payload.bytes!);
                      }
                      return _TextViewer(
                        text: payload.text ?? '',
                        name: widget.entry.name,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImageViewer extends StatelessWidget {
  const _ImageViewer({required this.bytes});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          color: const Color(0xFF04060A),
          width: double.infinity,
          child: InteractiveViewer(
            minScale: 0.8,
            maxScale: 5,
            child: Image.memory(
              bytes,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const Center(
                child: Text(
                  '无法解码这张图片',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TextViewer extends StatelessWidget {
  const _TextViewer({required this.text, required this.name});

  final String text;
  final String name;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) {
      return const Center(
        child: Text('文件是空的', style: TextStyle(color: AppColors.muted)),
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Scrollbar(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: SelectableText(
            text,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              height: 1.55,
              color: AppColors.textSoft,
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewLoading extends StatelessWidget {
  const _PreviewLoading();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
          const SizedBox(height: 14),
          Text('正在通过 SMB 读取…', style: AppText.mono),
        ],
      ),
    );
  }
}

class _PreviewError extends StatelessWidget {
  const _PreviewError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.image_not_supported_outlined,
                size: 38, color: AppColors.muted),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSoft, height: 1.5),
            ),
            const SizedBox(height: 18),
            OutlinedButton(onPressed: onRetry, child: const Text('重试')),
          ],
        ),
      ),
    );
  }
}

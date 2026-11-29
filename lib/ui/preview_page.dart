import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../state/browser_controller.dart';
import '../theme/app_theme.dart';
import '../util/file_kind.dart';
import '../util/format.dart';
import 'widgets/ambient_background.dart';
import 'widgets/common.dart';

/// In-app preview for plain text and common raster images. Images open as a
/// swipeable gallery of every image in the current folder. Everything is read
/// over SMB; no thumbnail cache is written to disk for private shares.
class PreviewPage extends StatefulWidget {
  const PreviewPage({
    super.key,
    required this.controller,
    required this.entry,
    this.gallery,
  });

  final BrowserController controller;

  /// The tapped file; the page starts here.
  final SmbEntry entry;

  /// Sibling images to swipe between. Falls back to [entry] alone.
  final List<SmbEntry>? gallery;

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  late final List<SmbEntry> _entries;
  late int _index;
  PageController? _pageController;
  final Map<String, Future<PreviewPayload>> _payloads = {};
  bool _downloading = false;
  bool _zoomed = false;

  SmbEntry get _current => _entries[_index];

  @override
  void initState() {
    super.initState();
    final source = widget.gallery;
    if (source == null || source.isEmpty) {
      _entries = <SmbEntry>[widget.entry];
      _index = 0;
    } else {
      final found = source.indexWhere((e) => e.path == widget.entry.path);
      _entries = found < 0 ? <SmbEntry>[widget.entry] : List.unmodifiable(source);
      _index = found < 0 ? 0 : found;
      if (_entries.length > 1) {
        _pageController = PageController(initialPage: _index);
      }
    }
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  Future<PreviewPayload> _payloadFor(SmbEntry entry) =>
      _payloads.putIfAbsent(entry.path, () => widget.controller.loadPreview(entry));

  Future<void> _download() async {
    setState(() => _downloading = true);
    final path = await widget.controller.downloadEntries([_current]);
    if (!mounted) return;
    setState(() => _downloading = false);
    if (path != null) {
      showAppSnack(context, '已保存到 $path');
    } else if (widget.controller.error != null) {
      showAppSnack(context, widget.controller.error!, error: true);
    }
  }

  void _retry(SmbEntry entry) {
    setState(() => _payloads.remove(entry.path));
  }

  @override
  Widget build(BuildContext context) {
    final kind = fileKindOf(_current.name, isDirectory: false);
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
                              _current.name,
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
                              '${labelFor(kind)} · ${formatBytes(_current.size)}',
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
                  child: Stack(
                    children: [
                      PageView.builder(
                        controller: _pageController,
                        allowImplicitScrolling: true,
                        physics: _zoomed
                            ? const NeverScrollableScrollPhysics()
                            : const PageScrollPhysics(),
                        itemCount: _entries.length,
                        onPageChanged: (value) => setState(() {
                          _index = value;
                          _zoomed = false;
                        }),
                        itemBuilder: (context, index) =>
                            _buildPage(_entries[index]),
                      ),
                      if (_entries.length > 1)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 16,
                          child: IgnorePointer(
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surface
                                      .withValues(alpha: 0.82),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: AppColors.line),
                                ),
                                child: Text(
                                  '${_index + 1} / ${_entries.length}',
                                  style: AppText.mono.copyWith(fontSize: 11),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPage(SmbEntry entry) {
    return FutureBuilder<PreviewPayload>(
      future: _payloadFor(entry),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _PreviewError(
            message: snapshot.error.toString(),
            onRetry: () => _retry(entry),
          );
        }
        if (!snapshot.hasData) {
          return const _PreviewLoading();
        }
        final payload = snapshot.data!;
        if (payload.bytes != null) {
          return _ImageViewer(
            bytes: payload.bytes!,
            onZoomChanged: (zoomed) {
              if (_zoomed != zoomed) setState(() => _zoomed = zoomed);
            },
          );
        }
        return _TextViewer(
          text: payload.text ?? '',
          name: entry.name,
        );
      },
    );
  }
}

class _ImageViewer extends StatefulWidget {
  const _ImageViewer({required this.bytes, required this.onZoomChanged});

  final Uint8List bytes;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late final TransformationController _transform;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform = TransformationController()..addListener(_handleTransform);
  }

  @override
  void dispose() {
    _transform.removeListener(_handleTransform);
    _transform.dispose();
    super.dispose();
  }

  /// While zoomed the drag belongs to the image, otherwise to the PageView.
  void _handleTransform() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.02;
    if (zoomed != _zoomed) {
      setState(() => _zoomed = zoomed);
      widget.onZoomChanged(zoomed);
    }
  }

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
            transformationController: _transform,
            minScale: 0.8,
            maxScale: 5,
            panEnabled: _zoomed,
            child: Image.memory(
              widget.bytes,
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

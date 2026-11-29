import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../data/models.dart';
import '../state/browser_controller.dart';
import '../theme/app_theme.dart';
import '../util/file_kind.dart';
import '../util/format.dart';
import 'connect_page.dart';
import 'preview_page.dart';
import 'widgets/ambient_background.dart';
import 'widgets/common.dart';
import 'widgets/file_views.dart';
import 'widgets/illustrations.dart';
import 'widgets/storage_meter.dart';

class BrowserPage extends StatefulWidget {
  const BrowserPage({super.key, required this.controller});

  final BrowserController controller;

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> {
  final _search = TextEditingController();
  final _crumbScroll = ScrollController();
  String? _shownError;
  String _lastCrumbPath = '';

  BrowserController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.addListener(_syncErrors);
    _search.text = c.query;
  }

  void _syncErrors() {
    final error = c.error;
    if (error == null || error == _shownError) return;
    _shownError = error;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showAppSnack(context, error, error: true);
      c.clearError();
    });
  }

  @override
  void dispose() {
    c.removeListener(_syncErrors);
    _search.dispose();
    _crumbScroll.dispose();
    super.dispose();
  }

  Future<void> _handleBack() async {
    if (c.selectionMode) {
      c.clearSelection();
      return;
    }
    if (c.canGoUp) {
      await c.goUp();
      return;
    }
    await _confirmExit();
  }

  /// At the share root a back gesture asks before closing the app. The dialog
  /// is a normal route, so another back press just dismisses it and the next
  /// one asks again.
  Future<void> _confirmExit() async {
    if (!mounted) return;
    final exit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('退出应用？'),
        content: const Text('已经回到共享根目录，确认后将关闭应用。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('留在应用'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (exit != true) return;
    await SystemNavigator.pop();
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
      child: PopScope(
        // Always intercept: going up one level, or confirming exit at root.
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          _handleBack();
        },
        child: Scaffold(
          backgroundColor: AppColors.bg,
          body: AmbientBackground(
            child: SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: c,
                builder: (context, _) => Column(
                  children: [
                    _buildHeader(context),
                    _buildCrumbs(context),
                    Expanded(
                      child: Stack(
                        children: [
                          _buildContent(context),
                          if (c.transfer != null)
                            Positioned(
                              left: 14,
                              right: 14,
                              bottom: 10,
                              child: _TransferCard(
                                progress: c.transfer!,
                                onCancel: c.cancelTransfer,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (c.selectionMode)
                      _SelectionBar(
                        controller: c,
                        onClose: c.clearSelection,
                        onSelectAll: c.selectAll,
                        onDownload: _downloadSelection,
                        onDelete: _confirmDeleteSelection,
                      )
                    else
                      _ActionDock(
                        onUpload: _upload,
                        onCreateFolder: _createFolder,
                      ),
                    SizedBox(height: MediaQuery.paddingOf(context).bottom),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      child: Column(
        children: [
          if (c.selectionMode)
            _buildSelectionHeader(context)
          else
            _buildTitleRow(context),
          const SizedBox(height: 8),
          if (c.diskUsage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 10, 6),
              child: StorageMeter(usage: c.diskUsage!),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 6, 0),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: TextField(
                      controller: _search,
                      onChanged: c.setQuery,
                      textInputAction: TextInputAction.search,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.text,
                      ),
                      decoration: InputDecoration(
                        hintText: '筛选当前目录',
                        prefixIcon: const Icon(Icons.search_rounded, size: 18),
                        prefixIconConstraints:
                            const BoxConstraints(minWidth: 38),
                        suffixIcon: c.query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _search.clear();
                                  c.setQuery('');
                                },
                                icon: const Icon(Icons.close_rounded, size: 16),
                              ),
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 4),
                        isDense: true,
                        fillColor: AppColors.surface.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _SquareButton(
                  icon: c.viewMode == ViewMode.list
                      ? Icons.grid_view_rounded
                      : Icons.view_agenda_outlined,
                  tooltip: c.viewMode == ViewMode.list ? '切换到网格' : '切换到列表',
                  onTap: c.toggleViewMode,
                ),
                _SquareButton(
                  icon: Icons.sort_rounded,
                  tooltip: '排序',
                  onTap: _showSortSheet,
                ),
                _SquareButton(
                  icon: Icons.refresh_rounded,
                  tooltip: '刷新',
                  onTap: c.loading ? null : () => c.refresh(showSpinner: true),
                ),
              ],
            ),
          ),
          AnimatedOpacity(
            opacity: c.loading ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: const SizedBox(
              height: 1.5,
              child: LinearProgressIndicator(
                minHeight: 1.5,
                backgroundColor: Colors.transparent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitleRow(BuildContext context) {
    return Row(
      children: [
        if (c.canGoUp)
          IconButton(
            onPressed: _handleBack,
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: '上一级',
          )
        else
          const Padding(
            padding: EdgeInsets.fromLTRB(8, 0, 8, 0),
            child: IconBadge(
              icon: Icons.dns_rounded,
              color: AppColors.amber,
              size: 38,
              radius: 12,
            ),
          ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      c.shareTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 19,
                        height: 1.2,
                        letterSpacing: -0.3,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const StatusDot(size: 6),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                c.serverLine,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.mono.copyWith(fontSize: 10.5),
              ),
            ],
          ),
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded, size: 20),
          color: AppColors.surfaceHigh,
          tooltip: '更多',
          onSelected: (value) {
            if (value == 'disconnect') _disconnect();
          },
          itemBuilder: (context) => const [
            PopupMenuItem(
              value: 'disconnect',
              child: Row(
                children: [
                  Icon(Icons.link_off_rounded, size: 18, color: AppColors.danger),
                  SizedBox(width: 10),
                  Text('断开连接'),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSelectionHeader(BuildContext context) {
    final selected = c.selectedEntries;
    final bytes =
        selected.where((e) => !e.isDirectory).fold<int>(0, (sum, e) => sum + (e.size ?? 0));
    return Row(
      children: [
        IconButton(
          onPressed: c.clearSelection,
          icon: const Icon(Icons.close_rounded),
          tooltip: '退出多选',
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '已选择 ${selected.length} 项',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                bytes > 0 ? formatBytes(bytes) : '长按文件可多选',
                style: AppText.mono.copyWith(fontSize: 10.5),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: c.selectAll,
          icon: const Icon(Icons.select_all_rounded),
          tooltip: '全选',
        ),
        IconButton(
          onPressed: _downloadSelection,
          icon: const Icon(Icons.download_rounded),
          tooltip: '下载所选',
        ),
        IconButton(
          onPressed: _confirmDeleteSelection,
          icon: const Icon(Icons.delete_outline_rounded),
          color: AppColors.danger,
          tooltip: '删除所选',
        ),
      ],
    );
  }

  Widget _buildCrumbs(BuildContext context) {
    final segments = c.crumbs;
    final activeRoot = segments.isEmpty;
    if (_lastCrumbPath != c.currentPath) {
      _lastCrumbPath = c.currentPath;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_crumbScroll.hasClients) return;
        _crumbScroll.animateTo(
          _crumbScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      });
    }
    return SizedBox(
      height: 38,
      child: ListView(
        controller: _crumbScroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        children: [
          _Crumb(
            label: '根目录',
            icon: Icons.home_rounded,
            active: activeRoot,
            onTap: activeRoot ? null : () => c.jumpTo(''),
          ),
          for (var i = 0; i < segments.length; i++) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 1),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: AppColors.muted,
              ),
            ),
            _Crumb(
              label: segments[i],
              active: i == segments.length - 1,
              onTap: i == segments.length - 1
                  ? null
                  : () => c.jumpTo(segments.take(i + 1).join('/')),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final entries = c.visibleEntries;
    if (c.loading && c.entries.isEmpty) {
      return const FileListSkeleton();
    }
    if (c.error != null && c.entries.isEmpty) {
      return _ErrorState(
        message: c.error!,
        onRetry: () => c.refresh(showSpinner: true),
      );
    }
    if (entries.isEmpty) {
      return _EmptyState(
        filtered: c.query.trim().isNotEmpty,
        onClearFilter: () {
          _search.clear();
          c.setQuery('');
        },
        onUpload: _upload,
        onCreateFolder: _createFolder,
      );
    }
    return RefreshIndicator(
      color: AppColors.amberInk,
      backgroundColor: AppColors.amber,
      onRefresh: () => c.refresh(),
      child: c.viewMode == ViewMode.list
          ? ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 2, bottom: 14),
              itemCount: entries.length,
              separatorBuilder: (_, __) => Container(
                height: 1,
                margin: const EdgeInsets.only(left: 66, right: 14),
                color: AppColors.lineSoft,
              ),
              itemBuilder: (context, index) {
                final entry = entries[index];
                c.ensureThumbnail(entry);
                return FileRow(
                  entry: entry,
                  thumbnail: c.thumbnailFor(entry),
                  selected: c.selectedPaths.contains(entry.path),
                  selectionMode: c.selectionMode,
                  onTap: () => _tapEntry(entry),
                  onLongPress: () => _longPress(entry),
                  onMore: () => _showEntrySheet(entry),
                );
              },
            )
          : GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
              gridDelegate:
                  const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.12,
              ),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                c.ensureThumbnail(entry);
                return FileGridTile(
                  entry: entry,
                  thumbnail: c.thumbnailFor(entry),
                  selected: c.selectedPaths.contains(entry.path),
                  selectionMode: c.selectionMode,
                  onTap: () => _tapEntry(entry),
                  onLongPress: () => _longPress(entry),
                  onMore: () => _showEntrySheet(entry),
                );
              },
            ),
    );
  }

  // ---- item interactions -------------------------------------------------

  void _tapEntry(SmbEntry entry) {
    if (c.selectionMode) {
      c.toggleSelection(entry);
      return;
    }
    if (entry.isDirectory) {
      c.openFolder(entry);
      return;
    }
    if (canPreviewInline(entry.name)) {
      _previewEntry(entry);
    } else {
      _showEntrySheet(entry);
    }
  }

  /// Images open as a swipeable gallery of every image in the current folder.
  void _previewEntry(SmbEntry entry) {
    final gallery = isInlineImage(entry.name)
        ? c.visibleEntries.where((item) => isInlineImage(item.name)).toList()
        : <SmbEntry>[entry];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PreviewPage(
          controller: c,
          entry: entry,
          gallery: gallery,
        ),
      ),
    );
  }

  /// Hand the file to the system's default viewer. The sheet must close first
  /// and must not reopen itself, or the sheet/dismiss loop becomes endless.
  Future<void> _openWithOther(SmbEntry entry) async {
    HapticFeedback.selectionClick();
    final path = await c.openEntry(entry);
    if (!mounted) return;
    if (path == null && c.error != null) {
      showAppSnack(context, c.error!, error: true);
    }
  }

  void _longPress(SmbEntry entry) {
    HapticFeedback.mediumImpact();
    if (c.selectionMode) {
      c.toggleSelection(entry);
    } else {
      c.startSelection(entry);
    }
  }

  Future<void> _showEntrySheet(SmbEntry entry) async {
    final kind = fileKindOf(entry.name, isDirectory: entry.isDirectory);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppColors.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    IconBadge(
                      icon: iconFor(kind),
                      color: tintFor(kind),
                      size: 48,
                      radius: 14,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              color: AppColors.text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              labelFor(kind),
                              if (!entry.isDirectory) formatBytes(entry.size),
                              formatDate(entry.modified),
                            ].join(' · '),
                            style: AppText.mono.copyWith(fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _SheetAction(
                  icon: entry.isDirectory
                      ? Icons.folder_open_rounded
                      : canPreviewInline(entry.name)
                          ? Icons.visibility_outlined
                          : Icons.open_in_new_rounded,
                  label: entry.isDirectory
                      ? '打开文件夹'
                      : canPreviewInline(entry.name)
                          ? '预览'
                          : '用其他应用打开',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    if (entry.isDirectory) {
                      c.openFolder(entry);
                    } else if (canPreviewInline(entry.name)) {
                      _previewEntry(entry);
                    } else {
                      _openWithOther(entry);
                    }
                  },
                ),
                _SheetAction(
                  icon: Icons.download_rounded,
                  label: entry.isDirectory ? '下载文件夹' : '下载到本机',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _downloadEntry(entry);
                  },
                ),
                _SheetAction(
                  icon: Icons.drive_file_rename_outline_rounded,
                  label: '重命名',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _rename(entry);
                  },
                ),
                _SheetAction(
                  icon: Icons.delete_outline_rounded,
                  label: '删除',
                  danger: true,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _confirmDelete([entry]);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _downloadEntry(SmbEntry entry) async {
    HapticFeedback.selectionClick();
    final path = await c.downloadEntries([entry]);
    if (!mounted) return;
    if (path != null) {
      showAppSnack(
        context,
        entry.isDirectory
            ? '文件夹已保存到 Downloads'
            : '已保存到 Downloads/${p.basename(path)}',
      );
    }
  }

  Future<void> _downloadSelection() async {
    final entries = c.selectedEntries;
    if (entries.isEmpty) return;
    final path = await c.downloadEntries(entries);
    if (!mounted) return;
    if (path != null) {
      c.clearSelection();
      showAppSnack(
        context,
        entries.length == 1
            ? '已保存到 Downloads/${p.basename(path)}'
            : '已下载 ${entries.length} 个项目到 Downloads',
      );
    }
  }

  Future<void> _upload() async {
    HapticFeedback.selectionClick();
    final ok = await c.uploadFiles();
    if (!mounted) return;
    if (ok) showAppSnack(context, '上传完成');
  }

  Future<void> _createFolder() async {
    final name = await _promptName(
      title: '新建文件夹',
      hint: '例如：照片备份',
      confirm: '创建',
    );
    if (name == null || !mounted) return;
    final ok = await c.createFolder(name);
    if (ok && mounted) showAppSnack(context, '已创建“$name”');
  }

  Future<void> _rename(SmbEntry entry) async {
    final name = await _promptName(
      title: '重命名',
      hint: entry.name,
      confirm: '保存',
      initial: entry.name,
    );
    if (name == null || name == entry.name || !mounted) return;
    final ok = await c.rename(entry, name);
    if (ok && mounted) showAppSnack(context, '已重命名为“$name”');
  }

  Future<String?> _promptName({
    required String title,
    required String hint,
    required String confirm,
    String? initial,
  }) {
    final controller =
        TextEditingController(text: initial ?? '');
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(fontSize: 15, color: AppColors.text),
          decoration: InputDecoration(hintText: hint),
          onSubmitted: (value) {
            final name = value.trim();
            if (name.isNotEmpty) Navigator.pop(dialogContext, name);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) Navigator.pop(dialogContext, name);
            },
            child: Text(confirm),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteSelection() async {
    final entries = c.selectedEntries;
    if (entries.isEmpty) return;
    await _confirmDelete(entries);
  }

  Future<void> _confirmDelete(List<SmbEntry> entries) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(entries.length == 1 ? '删除“${entries.first.name}”？' : '删除 ${entries.length} 个项目？'),
        content: const Text('删除后无法恢复，文件夹会连同内容一起删除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: const Color(0xFF1A0505),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await c.deleteEntries(entries);
    if (ok && mounted) {
      showAppSnack(
        context,
        entries.length == 1 ? '已删除“${entries.first.name}”' : '已删除 ${entries.length} 个项目',
      );
    }
  }

  Future<void> _disconnect() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('断开当前共享？'),
        content: const Text('保存的连接记录会保留，下次可以一键重连。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('断开'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await c.disconnect();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => ConnectPage(controller: c),
      ),
      (route) => false,
    );
  }

  Future<void> _showSortSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        Widget option(SortKey key, String label, IconData icon) {
          final active = c.sortKey == key;
          return _SheetAction(
            icon: icon,
            label: label,
            trailing: active
                ? Icon(
                    c.ascending
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    size: 18,
                    color: AppColors.amber,
                  )
                : null,
            onTap: () {
              c.setSort(key);
              Navigator.pop(sheetContext);
            },
          );
        }

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const Eyebrow('SORT / 排序'),
                const SizedBox(height: 10),
                option(SortKey.name, '名称', Icons.sort_by_alpha_rounded),
                option(SortKey.modified, '修改时间', Icons.schedule_rounded),
                option(SortKey.size, '文件大小', Icons.data_usage_rounded),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: 19,
              color: onTap == null ? AppColors.muted : AppColors.textSoft,
            ),
          ),
        ),
      ),
    );
  }
}

class _Crumb extends StatelessWidget {
  const _Crumb({
    required this.label,
    required this.active,
    this.icon,
    this.onTap,
  });

  final String label;
  final bool active;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: EdgeInsets.fromLTRB(icon == null ? 10 : 8, 6, 10, 6),
      decoration: BoxDecoration(
        color: active
            ? AppColors.amber.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: active
              ? AppColors.amber.withValues(alpha: 0.3)
              : Colors.transparent,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 14,
              color: active ? AppColors.amber : AppColors.muted,
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: AppText.mono.copyWith(
              fontSize: 11.5,
              color: active ? AppColors.amber : AppColors.textSoft,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: content,
    );
  }
}

class _ActionDock extends StatelessWidget {
  const _ActionDock({required this.onUpload, required this.onCreateFolder});

  final VoidCallback onUpload;
  final VoidCallback onCreateFolder;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 3, 14, 10),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: FilledButton.icon(
              onPressed: onUpload,
              icon: const Icon(Icons.upload_file_rounded, size: 20),
              label: const Text('上传文件'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: OutlinedButton.icon(
              onPressed: onCreateFolder,
              icon: const Icon(Icons.create_new_folder_outlined, size: 18),
              label: const Text('新建'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                backgroundColor: AppColors.surface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.controller,
    required this.onClose,
    required this.onSelectAll,
    required this.onDownload,
    required this.onDelete,
  });

  final BrowserController controller;
  final VoidCallback onClose;
  final VoidCallback onSelectAll;
  final VoidCallback onDownload;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 3, 14, 10),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, size: 20),
            tooltip: '退出多选',
          ),
          Expanded(
            child: Text(
              '已选 ${controller.selectedPaths.length} 项',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
          IconButton(
            onPressed: onSelectAll,
            icon: const Icon(Icons.select_all_rounded, size: 20),
            tooltip: '全选',
          ),
          IconButton(
            onPressed: onDownload,
            icon: const Icon(Icons.download_rounded, size: 20),
            tooltip: '下载',
          ),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            color: AppColors.danger,
            tooltip: '删除',
          ),
        ],
      ),
    );
  }
}

class _TransferCard extends StatelessWidget {
  const _TransferCard({required this.progress, required this.onCancel});

  final TransferProgress progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final ratio = progress.ratio;
    final percent = ratio == null ? null : '${(ratio * 100).round()}%';
    return Panel(
      color: AppColors.surfaceRaised,
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      radius: 18,
      child: Row(
        children: [
          const Icon(Icons.swap_vert_rounded, size: 18, color: AppColors.amber),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        progress.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                    if (percent != null)
                      Text(percent, style: AppText.mono.copyWith(color: AppColors.amber)),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 4,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onCancel,
            icon: const Icon(Icons.close_rounded, size: 18),
            tooltip: '取消',
          ),
        ],
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.danger : AppColors.textSoft;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
          child: Row(
            children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: danger ? AppColors.danger : AppColors.text,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.filtered,
    required this.onClearFilter,
    required this.onUpload,
    required this.onCreateFolder,
  });

  final bool filtered;
  final VoidCallback onClearFilter;
  final VoidCallback onUpload;
  final VoidCallback onCreateFolder;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(28, 36, 28, 24),
      children: [
        const Center(child: EmptyFolderArt(size: 156)),
        const SizedBox(height: 18),
        Text(
          filtered ? '没有匹配的文件' : '这个文件夹是空的',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          filtered ? '换个关键词，或清除筛选查看全部内容。' : '从手机上传文件，或创建一个新的文件夹开始整理。',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.55,
            color: AppColors.muted.withValues(alpha: 0.95),
          ),
        ),
        const SizedBox(height: 22),
        if (filtered)
          Center(
            child: OutlinedButton.icon(
              onPressed: onClearFilter,
              icon: const Icon(Icons.filter_alt_off_outlined, size: 17),
              label: const Text('清除筛选'),
            ),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: onUpload,
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: const Text('上传'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: onCreateFolder,
                icon: const Icon(Icons.create_new_folder_outlined, size: 17),
                label: const Text('新建文件夹'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
              ),
            ],
          ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Panel(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  size: 34, color: AppColors.danger),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.textSoft,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('重试'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

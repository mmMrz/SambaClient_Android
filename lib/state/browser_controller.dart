import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:dart_smb2/dart_smb2.dart' as smb2;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;

import '../data/connection_store.dart';
import '../data/models.dart';
import '../data/smb_service.dart';
import '../util/file_kind.dart';
import '../util/format.dart';

enum SortKey { name, size, modified }

enum ViewMode { list, grid }

/// Inline preview payload: image bytes or decoded text.
class PreviewPayload {
  const PreviewPayload.image(this.bytes) : text = null;
  const PreviewPayload.text(this.text) : bytes = null;

  final Uint8List? bytes;
  final String? text;
}

/// Owns the SMB session, the current directory and every browsing interaction.
class BrowserController extends ChangeNotifier {
  BrowserController({SmbService? service, ConnectionStore? store})
      : _service = service ?? SmbService(),
        _store = store ?? ConnectionStore();

  final SmbService _service;
  final ConnectionStore _store;

  List<SavedConnection> saved = const [];

  String host = '';
  String share = '';
  String username = '';

  String currentPath = '';
  List<SmbEntry> _entries = const [];
  SmbDiskUsage? diskUsage;

  bool loading = false;
  bool connecting = false;
  bool autoConnecting = false;
  bool disconnected = false;

  /// Set when the user explicitly disconnects, so returning to the connect
  /// screen does not immediately restore the same share again.
  bool suppressAutoConnect = false;
  String? error;

  String query = '';
  SortKey sortKey = SortKey.name;
  bool ascending = true;
  ViewMode viewMode = ViewMode.list;

  final Set<String> selectedPaths = {};
  bool selectionMode = false;

  TransferProgress? transfer;
  smb2.Smb2CancelToken? _cancelToken;
  bool _disposed = false;

  // Thumbnails are read over SMB and kept in memory only: share content must
  // never leak into the on-disk cache.
  static const _thumbBudget = 32 * 1024 * 1024;
  static const _thumbMaxSource = 20 * 1024 * 1024;
  static const _thumbConcurrency = 3;
  final Map<String, Uint8List> _thumbs = <String, Uint8List>{};
  final Set<String> _thumbQueued = <String>{};
  final Set<String> _thumbFailed = <String>{};
  final List<SmbEntry> _thumbQueue = <SmbEntry>[];
  int _thumbActive = 0;
  int _thumbBytes = 0;

  bool get isConnected => host.isNotEmpty && !disconnected;

  bool get canGoUp => currentPath.isNotEmpty;

  String get shareTitle => share.isEmpty ? host : share;

  String get serverLine => host.isEmpty
      ? ''
      : username.isEmpty
          ? host
          : '$username@$host';

  List<SmbEntry> get visibleEntries {
    final q = query.trim().toLowerCase();
    final items = q.isEmpty
        ? _entries
        : _entries.where((e) => e.name.toLowerCase().contains(q)).toList();
    final sorted = [...items];
    sorted.sort((a, b) {
      if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
      var result = switch (sortKey) {
        SortKey.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        SortKey.size => (a.size ?? 0).compareTo(b.size ?? 0),
        SortKey.modified =>
          (a.modified ?? DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(b.modified ?? DateTime.fromMillisecondsSinceEpoch(0)),
      };
      if (!ascending) result = -result;
      return result;
    });
    return sorted;
  }

  List<String> get crumbs => segmentsOf(currentPath);

  Future<void> init() async {
    saved = await _store.load();
    // Sweep stale copies of files handed to external viewers; leftovers from a
    // crash or force-stop are reclaimed here on the next launch.
    unawaited(_service.cleanTempCache());
    _notify();
  }

  Future<bool> connect({
    required String host,
    required String share,
    required String username,
    required String password,
    bool remember = true,
    bool silentAuto = false,
  }) async {
    final cleanHost = host.trim();
    final cleanShare = share.trim();
    if (cleanHost.isEmpty) {
      error = '请输入服务器地址，例如 192.168.1.10。';
      _notify();
      return false;
    }
    if (cleanShare.isEmpty) {
      error = '请输入共享名称，例如 public。';
      _notify();
      return false;
    }

    connecting = true;
    autoConnecting = silentAuto;
    error = null;
    _notify();

    try {
      await _service.connect(
        host: cleanHost,
        share: cleanShare,
        username: username,
        password: password,
      );
      this.host = cleanHost;
      this.share = cleanShare;
      this.username = username.trim();
      currentPath = '';
      disconnected = false;
      connecting = false;
      autoConnecting = false;
      _notify();

      if (remember) {
        // Persisting the shortcut is a convenience, not part of the session. A
        // keystore/storage failure must never turn a working connection into an
        // error screen the user cannot get past.
        try {
          saved = await _store.upsert(SavedConnection(
            host: cleanHost,
            share: cleanShare,
            username: username.trim(),
            password: password,
            lastUsedAt: DateTime.now(),
          ));
        } catch (_) {
          // Non-fatal: keep the live connection.
        }
      }
      await refresh(showSpinner: true);
      return true;
    } catch (e) {
      error = explainSmbError(e);
      connecting = false;
      autoConnecting = false;
      _notify();
      return false;
    }
  }

  /// Restore the most recent saved share on launch.
  Future<bool> autoConnect() async {
    if (saved.isEmpty) return false;
    final last = saved.first;
    return connect(
      host: last.host,
      share: last.share,
      username: last.username,
      password: last.password,
      remember: true,
      silentAuto: true,
    );
  }

  Future<void> forget(SavedConnection connection) async {
    saved = await _store.remove(connection);
    _notify();
  }

  Future<void> refresh({bool showSpinner = false}) async {
    if (!isConnected) return;
    if (showSpinner || _entries.isEmpty) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      _entries = await _service.list(currentPath);
      error = null;
      diskUsage = await _service.diskUsage();
    } catch (e) {
      error = explainSmbError(e);
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> openFolder(SmbEntry entry) async {
    if (!entry.isDirectory) return;
    currentPath = entry.path;
    _entries = const [];
    clearSelection();
    await refresh(showSpinner: true);
  }

  Future<void> goUp() async {
    if (!canGoUp) return;
    currentPath = parentOf(currentPath);
    _entries = const [];
    clearSelection();
    await refresh(showSpinner: true);
  }

  Future<void> jumpTo(String path) async {
    if (path == currentPath) return;
    currentPath = path;
    _entries = const [];
    clearSelection();
    await refresh(showSpinner: true);
  }

  void clearError() {
    if (error == null) return;
    error = null;
    _notify();
  }

  void setQuery(String value) {
    query = value;
    _notify();
  }

  void setSort(SortKey key) {
    if (sortKey == key) {
      ascending = !ascending;
    } else {
      sortKey = key;
      ascending = key == SortKey.name;
    }
    _notify();
  }

  void toggleViewMode() {
    viewMode = viewMode == ViewMode.list ? ViewMode.grid : ViewMode.list;
    _notify();
  }

  // ---- selection ---------------------------------------------------------

  void startSelection(SmbEntry entry) {
    selectionMode = true;
    selectedPaths
      ..clear()
      ..add(entry.path);
    _notify();
  }

  void toggleSelection(SmbEntry entry) {
    if (selectedPaths.contains(entry.path)) {
      selectedPaths.remove(entry.path);
    } else {
      selectedPaths.add(entry.path);
    }
    if (selectedPaths.isEmpty) selectionMode = false;
    _notify();
  }

  void selectAll() {
    selectedPaths
      ..clear()
      ..addAll(visibleEntries.map((e) => e.path));
    selectionMode = selectedPaths.isNotEmpty;
    _notify();
  }

  void clearSelection() {
    if (!selectionMode && selectedPaths.isEmpty) return;
    selectionMode = false;
    selectedPaths.clear();
    _notify();
  }

  List<SmbEntry> get selectedEntries =>
      _entries.where((e) => selectedPaths.contains(e.path)).toList();

  // ---- mutations ---------------------------------------------------------

  Future<bool> createFolder(String name) async {
    try {
      await _service.createDirectory(currentPath, name);
      await refresh();
      return true;
    } catch (e) {
      error = explainSmbError(e);
      _notify();
      return false;
    }
  }

  Future<bool> rename(SmbEntry entry, String newName) async {
    try {
      await _service.rename(entry.path, newName);
      _forgetThumbnail(entry.path);
      await refresh();
      return true;
    } catch (e) {
      error = explainSmbError(e);
      _notify();
      return false;
    }
  }

  Future<bool> deleteEntries(List<SmbEntry> entries) async {
    try {
      for (final entry in entries) {
        await _service.delete(entry.path, isDirectory: entry.isDirectory);
        _forgetThumbnail(entry.path);
      }
      clearSelection();
      await refresh();
      return true;
    } catch (e) {
      error = explainSmbError(e);
      _notify();
      return false;
    }
  }

  // ---- transfers ---------------------------------------------------------

  void cancelTransfer() {
    _cancelToken?.cancel();
  }

  Future<bool> uploadFiles() async {
    final picked = await FilePicker.pickFiles();
    final local = <({String path, String name, int size})>[];
    for (final file in picked) {
      final path = file.path;
      if (path == null) continue;
      local.add((
        path: path,
        name: file.name,
        size: file.lengthSync() ?? await file.length() ?? 0,
      ));
    }
    if (local.isEmpty) return false;

    final token = smb2.Smb2CancelToken();
    _cancelToken = token;
    final totalBytes = local.fold<int>(0, (sum, file) => sum + file.size);
    var completed = 0;
    try {
      for (var i = 0; i < local.length; i++) {
        final file = local[i];
        _setTransfer(TransferProgress(
          label: '上传 ${i + 1}/${local.length} · ${file.name}',
          received: completed,
          total: totalBytes,
        ));
        await _service.upload(
          file.path,
          currentPath,
          cancelToken: token,
          onProgress: (sent, _) {
            _setTransfer(TransferProgress(
              label: '上传 ${i + 1}/${local.length} · ${file.name}',
              received: completed + sent,
              total: totalBytes,
            ));
          },
        );
        completed += file.size;
        _forgetThumbnail(
          currentPath.isEmpty ? file.name : '$currentPath/${file.name}',
        );
        _setTransfer(TransferProgress(
          label: '上传 ${i + 1}/${local.length} · ${file.name}',
          received: completed,
          total: totalBytes,
        ));
      }
      return true;
    } catch (e) {
      if (!token.isCancelled) error = explainSmbError(e);
      return false;
    } finally {
      transfer = null;
      _cancelToken = null;
      await refresh();
    }
  }

  /// Save one or many entries into the app's Downloads directory.
  /// Folders are walked recursively.
  Future<String?> downloadEntries(List<SmbEntry> entries) async {
    if (entries.isEmpty) return null;
    final token = smb2.Smb2CancelToken();
    _cancelToken = token;
    try {
      final targets = <({SmbEntry remote, String localDir})>[];
      var totalBytes = 0;
      for (final entry in entries) {
        if (entry.isDirectory) {
          await _collectFiles(entry.path, entry.name, targets, token,
              onSize: (size) => totalBytes += size);
        } else {
          targets.add((remote: entry, localDir: ''));
          totalBytes += entry.size ?? 0;
        }
      }
      if (targets.isEmpty) return null;

      final root = await _service.downloadRoot();
      var received = 0;
      String? lastPath;
      for (var i = 0; i < targets.length; i++) {
        token.throwIfCancelled();
        final target = targets[i];
        final destDir = target.localDir.isEmpty
            ? root
            : p.join(root, target.localDir);
        await io.Directory(destDir).create(recursive: true);
        final baseReceived = received;
        lastPath = await _service.downloadToPath(
          target.remote.path,
          destDir,
          cancelToken: token,
          onProgress: (value, _) {
            _setTransfer(TransferProgress(
              label: '下载 ${i + 1}/${targets.length} · ${target.remote.name}',
              received: baseReceived + value,
              total: totalBytes,
            ));
          },
        );
        received += target.remote.size ?? 0;
      }
      return lastPath;
    } catch (e) {
      if (!token.isCancelled) error = explainSmbError(e);
      return null;
    } finally {
      transfer = null;
      _cancelToken = null;
    }
  }

  Future<void> _collectFiles(
    String dir,
    String localPrefix,
    List<({SmbEntry remote, String localDir})> out,
    smb2.Smb2CancelToken token, {
    required void Function(int size) onSize,
  }) async {
    final children = await _service.list(dir);
    for (final child in children) {
      token.throwIfCancelled();
      if (child.isDirectory) {
        await _collectFiles(child.path, p.join(localPrefix, child.name), out,
            token, onSize: onSize);
      } else {
        out.add((remote: child, localDir: localPrefix));
        onSize(child.size ?? 0);
      }
    }
  }

  /// Download to a temp file and hand it to the system's default viewer.
  Future<String?> openEntry(SmbEntry entry) async {
    final token = smb2.Smb2CancelToken();
    _cancelToken = token;
    try {
      _setTransfer(TransferProgress(
        label: '准备打开 · ${entry.name}',
        received: 0,
        total: entry.size ?? 0,
      ));
      final path = await _service.downloadToTemp(
        entry.path,
        cancelToken: token,
        onProgress: (value, total) {
          _setTransfer(TransferProgress(
            label: '准备打开 · ${entry.name}',
            received: value,
            total: total,
          ));
        },
      );
      final result = await OpenFilex.open(path);
      if (result.type != ResultType.done) {
        error = '没有可打开此文件的应用。';
        return null;
      }
      return path;
    } catch (e) {
      if (!token.isCancelled) error = explainSmbError(e);
      return null;
    } finally {
      transfer = null;
      _cancelToken = null;
    }
  }

  Future<PreviewPayload> loadPreview(SmbEntry entry) async {
    final size = entry.size ?? 0;
    if (isInlineImage(entry.name)) {
      if (size > 30 * 1024 * 1024) {
        throw SmbFailure('图片大于 30 MB，请先下载后再查看。');
      }
      // Reuse the bytes the list/grid already fetched for its thumbnail:
      // thumbnails keep the original file, so this avoids a second download.
      final cached = thumbnailFor(entry);
      if (cached != null) return PreviewPayload.image(cached);
      final bytes = await _service.readBytes(entry.path);
      if (!_disposed) _rememberThumbnail(entry.path, bytes);
      return PreviewPayload.image(bytes);
    }
    if (!canPreviewInline(entry.name)) {
      throw SmbFailure('该格式不支持内置预览，请用其他应用打开。');
    }
    if (size > 2 * 1024 * 1024) {
      throw SmbFailure('文本大于 2 MB，请先下载后再查看。');
    }
    final bytes = await _service.readBytes(entry.path);
    return PreviewPayload.text(
      utf8.decode(bytes, allowMalformed: true),
    );
  }

  /// Cached thumbnail bytes for [entry], if they have already been read.
  Uint8List? thumbnailFor(SmbEntry entry) {
    final bytes = _thumbs[entry.path];
    if (bytes == null) return null;
    // Re-insert to keep the LRU order fresh.
    _thumbs.remove(entry.path);
    _thumbs[entry.path] = bytes;
    return bytes;
  }

  /// Lazily fetch a thumbnail. Called from list/grid builders, so only rows
  /// that are actually on screen are read.
  void ensureThumbnail(SmbEntry entry) {
    if (!isInlineImage(entry.name)) return;
    final size = entry.size;
    if (size != null && size > _thumbMaxSource) return;
    if (_thumbs.containsKey(entry.path) ||
        _thumbQueued.contains(entry.path) ||
        _thumbFailed.contains(entry.path)) {
      return;
    }
    _thumbQueued.add(entry.path);
    _thumbQueue.add(entry);
    _pumpThumbnails();
  }

  void _pumpThumbnails() {
    while (_thumbActive < _thumbConcurrency && _thumbQueue.isNotEmpty) {
      final entry = _thumbQueue.removeAt(0);
      _thumbActive++;
      unawaited(_readThumbnail(entry));
    }
  }

  Future<void> _readThumbnail(SmbEntry entry) async {
    var loaded = false;
    try {
      final bytes = await _service.readBytes(entry.path);
      if (bytes.isNotEmpty && !_disposed) {
        _rememberThumbnail(entry.path, bytes);
        loaded = true;
      }
    } catch (_) {
      // A thumbnail is decoration; failures stay silent and show the icon.
      loaded = false;
    } finally {
      if (!loaded) _thumbFailed.add(entry.path);
      _thumbActive--;
      _thumbQueued.remove(entry.path);
      _notify();
      _pumpThumbnails();
    }
  }

  void _evictThumbnails() {
    while (_thumbBytes > _thumbBudget && _thumbs.isNotEmpty) {
      final oldest = _thumbs.keys.first;
      final removed = _thumbs.remove(oldest);
      if (removed != null) _thumbBytes -= removed.length;
    }
  }

  void _rememberThumbnail(String path, Uint8List bytes) {
    if (bytes.length > _thumbMaxSource) return;
    final previous = _thumbs.remove(path);
    if (previous != null) _thumbBytes -= previous.length;
    _thumbs[path] = bytes;
    _thumbBytes += bytes.length;
    _evictThumbnails();
  }

  /// Drop derived data for a path that was overwritten, renamed or removed,
  /// and for every thumbnail below it when it was a folder.
  void _forgetThumbnail(String path) {
    final prefix = '$path/';
    final stale = _thumbs.keys
        .where((key) => key == path || key.startsWith(prefix))
        .toList();
    for (final key in stale) {
      final removed = _thumbs.remove(key);
      if (removed != null) _thumbBytes -= removed.length;
      _thumbFailed.remove(key);
    }
    _thumbFailed.remove(path);
  }

  void _clearThumbnails() {
    _thumbs.clear();
    _thumbQueue.clear();
    _thumbQueued.clear();
    _thumbFailed.clear();
    _thumbBytes = 0;
  }

  Future<void> disconnect() async {
    suppressAutoConnect = true;
    await _service.disconnect();
    disconnected = true;
    host = '';
    share = '';
    username = '';
    _entries = const [];
    diskUsage = null;
    currentPath = '';
    _clearThumbnails();
    clearSelection();
    _notify();
  }

  void _setTransfer(TransferProgress progress) {
    transfer = progress;
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelToken?.cancel();
    _clearThumbnails();
    _service.disconnect();
    super.dispose();
  }

  /// Current directory contents, before search filtering.
  List<SmbEntry> get entries => _entries;
}

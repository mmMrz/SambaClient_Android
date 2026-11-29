import 'dart:async' show unawaited;
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:dart_smb2/dart_smb2.dart' as smb2;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../util/format.dart';
import 'models.dart';

/// A user-facing SMB failure with an already translated message.
class SmbFailure implements Exception {
  SmbFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

String explainSmbError(Object error) {
  if (error is smb2.Smb2Exception) {
    return switch (error.type) {
      smb2.Smb2ErrorType.auth =>
        '登录失败：请检查用户名、密码，或尝试“域名\\用户”格式。',
      smb2.Smb2ErrorType.accessDenied => '服务器拒绝了访问：当前账号没有该共享的权限。',
      smb2.Smb2ErrorType.notFound => '找不到共享或路径，请确认共享名称。',
      smb2.Smb2ErrorType.connection => '无法连接服务器，请检查地址、Wi-Fi 与 445 端口。',
      smb2.Smb2ErrorType.timeout => '连接超时：服务器未响应，可能被防火墙拦截。',
      smb2.Smb2ErrorType.diskFull => '存储空间不足。',
      smb2.Smb2ErrorType.cancelled => '操作已取消。',
      smb2.Smb2ErrorType.invalidParam => '路径或参数无效。',
      _ => error.message.isEmpty ? 'SMB 操作失败。' : error.message,
    };
  }
  if (error is SmbFailure) return error.message;
  if (error is io.FileSystemException) return '本地文件操作失败：${error.message}';
  return error.toString();
}

/// Thin wrapper around one authenticated `dart_smb2` pool.
///
/// The app keeps a single share open at a time: that is what a phone file
/// browser needs, and one pool avoids extra TCP sessions on weaker NAS boxes.
class SmbService {
  smb2.Smb2Pool? _pool;

  bool get isConnected => _pool != null;

  smb2.Smb2Pool get _requirePool {
    final pool = _pool;
    if (pool == null) throw SmbFailure('尚未连接共享。');
    return pool;
  }

  Future<void> connect({
    required String host,
    required String share,
    String username = '',
    String password = '',
  }) async {
    final user = username.trim();
    final smb2.Smb2Pool pool;
    try {
      pool = await smb2.Smb2Pool.connect(
        host: host.trim(),
        share: share.trim(),
        user: user.isEmpty ? null : user,
        password: user.isEmpty ? null : password,
        workers: 3,
        timeout: const Duration(seconds: 20),
      );
    } catch (error) {
      throw SmbFailure(explainSmbError(error));
    }
    final previous = _pool;
    _pool = pool;
    if (previous != null) unawaited(previous.disconnect());
  }

  Future<List<SmbEntry>> list(String remoteDir) async {
    try {
      final entries = await _requirePool.listDirectory(remoteDir);
      final items = <SmbEntry>[
        for (final entry in entries)
          SmbEntry(
            name: entry.name,
            path: joinRemote(remoteDir, entry.name),
            isDirectory: entry.isDirectory,
            size: entry.isDirectory ? null : entry.size,
            modified: entry.stat.modified,
          ),
      ];
      items.sort((a, b) {
        if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return items;
    } catch (error) {
      throw SmbFailure(explainSmbError(error));
    }
  }

  Future<SmbDiskUsage?> diskUsage() async {
    final pool = _pool;
    if (pool == null) return null;
    try {
      final stats = await pool.statvfs('');
      if (stats.totalSize <= 0) return null;
      return SmbDiskUsage(
        totalBytes: stats.totalSize,
        freeBytes: stats.freeSize,
      );
    } catch (_) {
      // Capacity is optional metadata; browsing must keep working without it.
      return null;
    }
  }

  Future<Uint8List> readBytes(String remotePath) async {
    try {
      return await _requirePool.readFile(remotePath);
    } catch (error) {
      throw SmbFailure(explainSmbError(error));
    }
  }

  Future<void> downloadTo(
    String remotePath,
    String destination, {
    void Function(int received, int total)? onProgress,
    smb2.Smb2CancelToken? cancelToken,
  }) async {
    try {
      await _requirePool.downloadToFile(
        remotePath,
        destination,
        onProgress: onProgress,
        cancelToken: cancelToken,
      );
    } catch (error) {
      throw SmbFailure(explainSmbError(error));
    }
  }

  /// Copies handed to external viewers live under the app cache directory.
  /// Keep them a day so slow players can finish reading, then sweep.
  static const tempMaxAge = Duration(hours: 24);

  Future<io.Directory> _openTempDir() async {
    final base = await getTemporaryDirectory();
    final dir = io.Directory(p.join(base.path, 'opened'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Deletes opened-file copies older than [maxAge]. Only touches the app's
  /// cache folder, never the user's explicit Downloads directory.
  Future<void> cleanTempCache({Duration maxAge = tempMaxAge}) async {
    try {
      final dir = await _openTempDir();
      final cutoff = DateTime.now().subtract(maxAge);
      await _sweep(dir, cutoff);
      // Earlier builds dropped copies straight into the cache root.
      await _sweep(await getTemporaryDirectory(), cutoff, legacyOnly: true);
    } catch (_) {
      // Cache cleanup is best-effort and must never block the app.
    }
  }

  Future<void> _sweep(
    io.Directory dir,
    DateTime cutoff, {
    bool legacyOnly = false,
  }) async {
    final legacy = RegExp(r'^\d{16}_');
    await for (final item in dir.list(followLinks: false)) {
      if (item is! io.File) continue;
      if (legacyOnly && !legacy.hasMatch(p.basename(item.path))) continue;
      try {
        final stat = await item.stat();
        if (stat.modified.isBefore(cutoff)) await item.delete();
      } catch (_) {
        // A viewer may still hold this file; leave it for the next sweep.
      }
    }
  }

  /// Download into the app's temporary directory for preview/opening.
  Future<String> downloadToTemp(
    String remotePath, {
    void Function(int received, int total)? onProgress,
    smb2.Smb2CancelToken? cancelToken,
  }) async {
    final dir = await _openTempDir();
    // Bound the cache even when the app stays installed for a long time.
    await cleanTempCache();
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final fileName = sanitizeName(baseNameOf(remotePath));
    final dest = p.join(dir.path, '${stamp}_$fileName');
    try {
      await downloadTo(remotePath, dest,
          onProgress: onProgress, cancelToken: cancelToken);
    } catch (_) {
      // Cancel/failure must not leave a half file behind.
      try {
        final partial = io.File(dest);
        if (await partial.exists()) await partial.delete();
      } catch (_) {}
      rethrow;
    }
    return dest;
  }

  /// Directory where downloads are kept: app-specific external storage, so no
  /// storage permission is needed on any modern Android version.
  Future<String> downloadRoot() async {
    final root = await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
    final dir = io.Directory(p.join(root.path, 'Downloads'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  /// Download one share file into [destDir], never overwriting an existing
  /// local file. Returns the saved path.
  Future<String> downloadToPath(
    String remotePath,
    String destDir, {
    void Function(int received, int total)? onProgress,
    smb2.Smb2CancelToken? cancelToken,
  }) async {
    await io.Directory(destDir).create(recursive: true);
    final fileName = sanitizeName(baseNameOf(remotePath));
    final dest = uniqueLocalPath(destDir, fileName);
    await downloadTo(remotePath, dest,
        onProgress: onProgress, cancelToken: cancelToken);
    return dest;
  }

  Future<void> upload(
    String localPath,
    String remoteDir, {
    void Function(int sent, int total)? onProgress,
    smb2.Smb2CancelToken? cancelToken,
  }) async {
    final name = sanitizeName(p.basename(localPath));
    final target = joinRemote(remoteDir, name);
    try {
      await _requirePool.uploadFile(
        localPath,
        target,
        onProgress: onProgress,
        cancelToken: cancelToken,
      );
    } catch (error) {
      throw SmbFailure(explainSmbError(error));
    }
  }

  Future<void> createDirectory(String parent, String name) async {
    final clean = sanitizeName(name);
    if (clean.isEmpty) throw SmbFailure('文件夹名称不能为空。');
    try {
      await _requirePool.mkdir(joinRemote(parent, clean), recursive: true);
    } catch (error) {
      throw SmbFailure(explainSmbError(error));
    }
  }

  Future<void> rename(String remotePath, String newName) async {
    final clean = sanitizeName(newName);
    if (clean.isEmpty) throw SmbFailure('名称不能为空。');
    final parent = parentOf(remotePath);
    try {
      await _requirePool.rename(
        remotePath,
        joinRemote(parent, clean),
        overwrite: false,
      );
    } catch (error) {
      throw SmbFailure(explainSmbError(error));
    }
  }

  Future<void> delete(String remotePath, {required bool isDirectory}) async {
    try {
      if (isDirectory) {
        await _requirePool.rmdir(remotePath, recursive: true);
      } else {
        await _requirePool.deleteFile(remotePath);
      }
    } catch (error) {
      throw SmbFailure(explainSmbError(error));
    }
  }

  Future<void> disconnect() async {
    final pool = _pool;
    _pool = null;
    if (pool == null) return;
    try {
      await pool.disconnect();
    } catch (_) {
      // The socket is going away with the session either way.
    }
  }
}

/// Add "(1)", "(2)"… before the extension instead of overwriting a download.
String uniqueLocalPath(String dir, String fileName) {
  var candidate = p.join(dir, fileName);
  if (!io.File(candidate).existsSync()) return candidate;
  final stem = p.basenameWithoutExtension(fileName);
  final ext = p.extension(fileName);
  var index = 1;
  while (io.File(candidate).existsSync()) {
    candidate = p.join(dir, '$stem ($index)$ext');
    index++;
  }
  return candidate;
}

/// Domain models shared by the SMB service, storage and UI layers.
library;

class SmbEntry {
  const SmbEntry({
    required this.name,
    required this.path,
    required this.isDirectory,
    this.size,
    this.modified,
  });

  final String name;

  /// Share-relative path with forward slashes; '' is the share root.
  final String path;
  final bool isDirectory;
  final int? size;
  final DateTime? modified;

  String get extension {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }
}

class SmbDiskUsage {
  const SmbDiskUsage({required this.totalBytes, required this.freeBytes});

  final int totalBytes;
  final int freeBytes;

  int get usedBytes {
    final used = totalBytes - freeBytes;
    return used < 0 ? 0 : used;
  }

  double get usedRatio =>
      totalBytes <= 0 ? 0 : (usedBytes / totalBytes).clamp(0.0, 1.0);
}

class SavedConnection {
  const SavedConnection({
    required this.host,
    required this.share,
    required this.username,
    required this.password,
    required this.lastUsedAt,
  });

  final String host;
  final String share;
  final String username;
  final String password;
  final DateTime lastUsedAt;

  String get label => '\\\\$host\\$share';

  String get accountLabel => username.isEmpty ? '匿名 / Guest' : username;

  Map<String, Object?> toJson() => {
        'host': host,
        'share': share,
        'username': username,
        'password': password,
        'lastUsedAt': lastUsedAt.toIso8601String(),
      };

  static SavedConnection? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final host = raw['host'];
    final share = raw['share'];
    if (host is! String || share is! String || host.isEmpty || share.isEmpty) {
      return null;
    }
    final username = raw['username'];
    final password = raw['password'];
    final lastUsed = raw['lastUsedAt'];
    return SavedConnection(
      host: host,
      share: share,
      username: username is String ? username : '',
      password: password is String ? password : '',
      lastUsedAt: lastUsed is String
          ? DateTime.tryParse(lastUsed) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class TransferProgress {
  const TransferProgress({
    required this.label,
    required this.received,
    required this.total,
    this.cancellable = true,
  });

  final String label;
  final int received;
  final int total;
  final bool cancellable;

  double? get ratio =>
      total <= 0 ? null : (received / total).clamp(0.0, 1.0);
}

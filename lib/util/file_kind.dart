import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum FileKind { folder, image, video, audio, archive, document, code, other }

/// Extension buckets drive the icon, tint and "quick preview" decision.
FileKind fileKindOf(String name, {required bool isDirectory}) {
  if (isDirectory) return FileKind.folder;
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  const groups = <FileKind, Set<String>>{
    FileKind.image: {
      'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic', 'heif', 'avif',
    },
    FileKind.video: {
      'mp4', 'mkv', 'mov', 'avi', 'wmv', 'flv', 'webm', 'm4v', 'ts',
    },
    FileKind.audio: {'mp3', 'flac', 'wav', 'aac', 'ogg', 'm4a', 'ape'},
    FileKind.archive: {'zip', 'rar', '7z', 'tar', 'gz', 'bz2', 'xz', 'iso'},
    FileKind.document: {
      'txt', 'md', 'pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx',
      'csv', 'rtf', 'epub',
    },
    FileKind.code: {
      'dart', 'js', 'ts', 'json', 'xml', 'yaml', 'yml', 'html', 'css',
      'py', 'java', 'kt', 'c', 'h', 'cpp', 'go', 'rs', 'sh', 'ps1', 'sql',
    },
  };
  return groups.entries
      .firstWhere((e) => e.value.contains(ext), orElse: () => const MapEntry(
            FileKind.other,
            <String>{},
          ))
      .key;
}

IconData iconFor(FileKind kind) => switch (kind) {
      FileKind.folder => Icons.folder_rounded,
      FileKind.image => Icons.image_rounded,
      FileKind.video => Icons.movie_rounded,
      FileKind.audio => Icons.graphic_eq_rounded,
      FileKind.archive => Icons.folder_zip_rounded,
      FileKind.document => Icons.description_rounded,
      FileKind.code => Icons.terminal_rounded,
      FileKind.other => Icons.insert_drive_file_rounded,
    };

Color tintFor(FileKind kind) => switch (kind) {
      FileKind.folder => AppColors.amber,
      FileKind.image => AppColors.teal,
      FileKind.video => AppColors.violet,
      FileKind.audio => const Color(0xFFF49AC2),
      FileKind.archive => const Color(0xFFF2A65A),
      FileKind.document => AppColors.blue,
      FileKind.code => AppColors.green,
      FileKind.other => AppColors.muted,
    };

String labelFor(FileKind kind) => switch (kind) {
      FileKind.folder => '文件夹',
      FileKind.image => '图片',
      FileKind.video => '视频',
      FileKind.audio => '音频',
      FileKind.archive => '压缩包',
      FileKind.document => '文档',
      FileKind.code => '代码',
      FileKind.other => '文件',
    };

/// Text files can be previewed inline; images are decoded too. Big files fall
/// back to downloading because decoding them on the phone would be wasteful.
bool canPreview(FileKind kind) =>
    kind == FileKind.image || kind == FileKind.document || kind == FileKind.code;

bool isLikelyText(String name) {
  final kind = fileKindOf(name, isDirectory: false);
  return kind == FileKind.document || kind == FileKind.code;
}

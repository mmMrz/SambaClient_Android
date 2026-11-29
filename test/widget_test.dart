import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:samba_client_android/data/models.dart';
import 'package:samba_client_android/theme/app_theme.dart';
import 'package:samba_client_android/ui/widgets/file_views.dart';
import 'package:samba_client_android/util/format.dart';

void main() {
  group('format helpers', () {
    test('sizes are human readable', () {
      expect(formatBytes(null), '—');
      expect(formatBytes(0), '0 B');
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1024), '1 KB');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(5 * 1024 * 1024), '5 MB');
    });

    test('remote paths use forward slashes', () {
      expect(joinRemote('', 'a'), 'a');
      expect(joinRemote('a', 'b'), 'a/b');
      expect(parentOf('a/b/c'), 'a/b');
      expect(parentOf('a'), '');
      expect(segmentsOf('a/b'), ['a', 'b']);
      expect(baseNameOf('a/b/c.txt'), 'c.txt');
    });

    test('invalid characters are stripped from names', () {
      expect(sanitizeName(r'a:b*c?.txt'), 'a_b_c_.txt');
      expect(sanitizeName('  report '), 'report');
    });
  });

  testWidgets('file row shows name, size and handles taps', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: FileRow(
            entry: SmbEntry(
              name: 'demo.mp4',
              path: 'videos/demo.mp4',
              isDirectory: false,
              size: 2048,
              modified: DateTime(2026, 1, 2, 10, 30),
            ),
            selected: false,
            selectionMode: false,
            onTap: () => tapped = true,
            onLongPress: () {},
            onMore: () {},
          ),
        ),
      ),
    );

    expect(find.text('demo.mp4'), findsOneWidget);
    expect(find.textContaining('2 KB'), findsOneWidget);

    await tester.tap(find.text('demo.mp4'));
    expect(tapped, isTrue);
  });
}

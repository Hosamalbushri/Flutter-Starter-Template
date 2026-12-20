import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('feature presentation code does not define raw color constants', () {
    final roots = <Directory>[
      Directory('packages/shared_ui/lib/src'),
      Directory('packages/app_ui/lib/src/widgets'),
      ...Directory('packages/features').listSync().whereType<Directory>().map(
        (d) => Directory('${d.path}/lib/src/presentation'),
      ),
    ];
    final rawColor = RegExp(r'Color\(0x|\bColors\.');
    final violations = <String>[];
    for (final root in roots) {
      if (!root.existsSync()) continue;
      for (final file
          in root
              .listSync(recursive: true)
              .whereType<File>()
              .where((file) => file.path.endsWith('.dart'))) {
        final lines = file.readAsLinesSync();
        for (final line in lines) {
          final trimmed = line.trimLeft();
          if (trimmed.startsWith('//')) continue;
          if (rawColor.hasMatch(line)) {
            violations.add('${file.path}: $trimmed');
            break;
          }
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason: 'Feature UI must consume ColorScheme/SemanticColors tokens.',
    );
  });

  test('Document Center has no directly embedded Text literals', () {
    final root = Directory(
      'packages/features/document_center/lib/src/presentation',
    );
    if (!root.existsSync()) return;
    final literal = RegExp(r'''Text\(\s*(?:const\s+)?['\"]''');
    final violations = <String>[];
    for (final file
        in root
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))) {
      if (literal.hasMatch(file.readAsStringSync())) {
        violations.add(file.path);
      }
    }
    expect(violations, isEmpty);
  });

  test('bookmark detail does not reintroduce feature-owned color tokens', () {
    expect(
      File(
        'packages/features/bookmarks/lib/src/presentation/widgets/detail/'
        'bookmark_detail_colors.dart',
      ).existsSync(),
      isFalse,
    );
  });

  test('Android predictive back callback is explicitly enabled', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(
      manifest,
      contains('android:enableOnBackInvokedCallback="true"'),
    );
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/verify_template.dart' as verification;

void main() {
  test(
    'derived copy excludes local material regardless of Git tracking',
    () async {
      final source = Directory.systemTemp.createTempSync(
        'template_copy_source_',
      );
      final destination = Directory.systemTemp.createTempSync(
        'template_copy_target_',
      );
      addTearDown(() {
        source.deleteSync(recursive: true);
        destination.deleteSync(recursive: true);
      });
      Future<void> git(List<String> args) async {
        final result = await Process.run(
          'git',
          args,
          workingDirectory: source.path,
        );
        expect(result.exitCode, 0, reason: '${result.stderr}');
      }

      void write(String path) {
        File('${source.path}/$path')
          ..createSync(recursive: true)
          ..writeAsStringSync(path);
      }

      const excludedDirectories = [
        'docs/local',
        '.artifacts',
        '.claude/worktrees',
        'docs/plans',
        'docs/superpowers',
      ];
      const included = [
        'AGENTS.md',
        '.agents/skills/flutter-arms-feature/SKILL.md',
        'docs/ai/ARCHITECTURE.md',
        'docs/recipes/example.md',
        'docs/locality/example.md',
        'lib/main.dart',
      ];
      await git(['init', '--quiet']);
      for (final dir in excludedDirectories) {
        write('$dir/tracked.md');
      }
      write('.claude/settings.local.json');
      included.take(3).forEach(write);
      await git(['add', '.']);
      for (final dir in excludedDirectories) {
        write('$dir/untracked.md');
      }
      included.skip(3).forEach(write);
      // Source-side ignore rules are intentionally absent.
      final before = await Process.run('git', [
        'status',
        '--porcelain',
      ], workingDirectory: source.path);
      await verification.copyTemplate(source, destination);
      final copied = destination
          .listSync(recursive: true)
          .whereType<File>()
          .map(
            (file) => file.path
                .substring(destination.path.length + 1)
                .replaceAll(Platform.pathSeparator, '/'),
          )
          .toSet();
      expect(copied, included.toSet());
      for (final path in included) {
        expect(File('${destination.path}/$path').readAsStringSync(), path);
      }
      final after = await Process.run('git', [
        'status',
        '--porcelain',
      ], workingDirectory: source.path);
      expect(after.stdout, before.stdout);
      // Exercise the singleton settings path as an untracked file too.
      await git(['rm', '--cached', '.claude/settings.local.json']);
      await verification.copyTemplate(source, destination);
      expect(
        File('${destination.path}/.claude/settings.local.json').existsSync(),
        isFalse,
      );
    },
  );
}

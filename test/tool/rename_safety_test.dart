import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final display in [
    'R&D Notes',
    'A: B',
    'A "quoted" App',
    "Sam's Notes",
    '中文笔记',
  ]) {
    test('rename safely encodes $display and is idempotent', () async {
      final fixture = Directory.systemTemp.createTempSync('rename_safety_');
      addTearDown(() => fixture.deleteSync(recursive: true));
      void write(String path, String value) {
        File('${fixture.path}/$path')
          ..createSync(recursive: true)
          ..writeAsStringSync(value);
      }

      write(
        'pubspec.yaml',
        'name: flutter_arms\ndescription: Flutter Arms template\n',
      );
      write('tool/rename.dart', File('tool/rename.dart').readAsStringSync());
      write('lib/main.dart', "void main() { print('Flutter Arms'); }\n");
      write('env/dev.example.json', '{"APP_NAME":"Flutter Arms Dev"}');
      write('web/manifest.json', '{"name":"flutter_arms"}');
      write('web/index.html', '<title>flutter_arms</title>');
      write(
        'ios/Runner/Info.plist',
        '<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleDisplayName</key><string>Flutter Arms</string></dict></plist>',
      );
      write(
        'ios/Runner.xcodeproj/project.pbxproj',
        'APP_DISPLAY_NAME = "Flutter Arms";',
      );
      const skill =
          '---\nname: flutter-arms-feature\n'
          'description: Flutter Arms feature workflow\n---\n'
          "import 'package:flutter_arms/core/result/result.dart';\n";
      write('.agents/skills/flutter-arms-feature/SKILL.md', skill);
      write(
        'docs/recipes/example.md',
        '`package:flutter_arms/core/result/result.dart`',
      );
      write(
        'docs/local/history/source.md',
        'Flutter Arms: package:flutter_arms/original.dart',
      );
      write('LICENSE', 'Copyright Flutter Arms');
      write(
        'README.md',
        '# Flutter Arms\nDerived from Flutter Arms (flutter_arms).\n',
      );
      final args = [
        'tool/rename.dart',
        '--name',
        'my_app',
        '--package',
        'com.example.my_app',
        '--display',
        display,
      ];
      final result = await Process.run(
        Platform.environment['PROJECT_DART_BIN'] ?? 'dart',
        args,
        workingDirectory: fixture.path,
      );
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final program = await Process.run(
        Platform.environment['PROJECT_DART_BIN'] ?? 'dart',
        ['lib/main.dart'],
        workingDirectory: fixture.path,
      );
      expect(program.exitCode, 0, reason: '${program.stderr}');
      expect((program.stdout as String).trim(), display);
      expect(
        (jsonDecode(
          File('${fixture.path}/env/dev.example.json').readAsStringSync(),
        ) as Map)['APP_NAME'],
        '$display Dev',
      );
      expect(
        (jsonDecode(
          File('${fixture.path}/web/manifest.json').readAsStringSync(),
        ) as Map)['name'],
        display,
      );
      if (Platform.isMacOS) {
        final plist = await Process.run('plutil', [
          '-lint',
          '${fixture.path}/ios/Runner/Info.plist',
        ]);
        expect(plist.exitCode, 0, reason: '${plist.stdout}');
      }
      final renamedSkill = File(
        '${fixture.path}/.agents/skills/flutter-arms-feature/SKILL.md',
      ).readAsStringSync();
      expect(
        renamedSkill,
        skill.replaceAll('package:flutter_arms/', 'package:my_app/'),
      );
      expect(
        File('${fixture.path}/docs/recipes/example.md').readAsStringSync(),
        contains('package:my_app/'),
      );
      expect(
        File('${fixture.path}/docs/local/history/source.md').readAsStringSync(),
        'Flutter Arms: package:flutter_arms/original.dart',
      );
      expect(
        File('${fixture.path}/LICENSE').readAsStringSync(),
        'Copyright Flutter Arms',
      );
      expect(
        File('${fixture.path}/README.md').readAsStringSync(),
        '# $display\nDerived from Flutter Arms (flutter_arms).\n',
      );
      final before = {
        for (final f in fixture.listSync(recursive: true).whereType<File>())
          f.path: f.readAsBytesSync(),
      };
      final again = await Process.run(
        Platform.environment['PROJECT_DART_BIN'] ?? 'dart',
        args,
        workingDirectory: fixture.path,
      );
      expect(again.exitCode, 0, reason: '${again.stderr}');
      for (final entry in before.entries) {
        expect(File(entry.key).readAsBytesSync(), entry.value);
      }
    });
  }

  for (final change in {
    'package': 'com.example.different',
    'ios-bundle-id': 'com.example.different',
    'display': 'Different App',
    'invalid-display': r'$(PRODUCT_NAME)',
    'partial': '',
    'modified-config': '',
    'missing-config': '',
    'stale-import': '',
  }.entries) {
    test('rename rejects ${change.key} without writing', () async {
      final fixture = Directory.systemTemp.createTempSync('rename_identity_');
      addTearDown(() => fixture.deleteSync(recursive: true));
      void write(String path, String value) {
        File('${fixture.path}/$path')
          ..createSync(recursive: true)
          ..writeAsStringSync(value);
      }

      write('pubspec.yaml', 'name: flutter_arms\n');
      write('tool/rename.dart', File('tool/rename.dart').readAsStringSync());
      write(
        'android/app/build.gradle.kts',
        'namespace = "com.indiegeeker.flutter_arms"\napplicationId = "com.indiegeeker.flutter_arms"\n',
      );
      write('web/manifest.json', '{"name":"flutter_arms"}');
      final args = [
        'tool/rename.dart',
        '--name',
        'my_app',
        '--package',
        'com.example.my_app',
        '--display',
        'My App',
      ];
      Future<ProcessResult> run() => Process.run(
        Platform.environment['PROJECT_DART_BIN'] ?? 'dart',
        args,
        workingDirectory: fixture.path,
      );
      if (change.key == 'partial') {
        write('pubspec.yaml', 'name: my_app\n');
      } else {
        final first = await run();
        expect(first.exitCode, 0, reason: '${first.stdout}\n${first.stderr}');
        switch (change.key) {
          case 'modified-config':
            write(
              'android/app/build.gradle.kts',
              'namespace = "com.example.wrong"\n',
            );
          case 'missing-config':
            File('${fixture.path}/web/manifest.json').deleteSync();
          case 'stale-import':
            write(
              '.agents/skills/flutter-arms-feature/SKILL.md',
              'Use `package:flutter_arms/core/result/result.dart`.',
            );
          case 'ios-bundle-id':
            args.addAll(['--ios-bundle-id', change.value]);
          default:
            final flag = change.key == 'invalid-display'
                ? 'display'
                : change.key;
            args[args.indexOf('--$flag') + 1] = change.value;
        }
      }
      final before = {
        for (final file in fixture.listSync(recursive: true).whereType<File>())
          file.path: file.readAsBytesSync(),
      };
      final rejected = await run();
      expect(rejected.exitCode, isNot(0));
      expect(rejected.stdout, isNot(contains('Already renamed')));
      expect(
        fixture.listSync(recursive: true).whereType<File>().length,
        before.length,
      );
      for (final entry in before.entries) {
        expect(File(entry.key).readAsBytesSync(), entry.value);
      }
    });
  }

  test('rename rerun accepts unrelated configuration edits', () async {
    final fixture = Directory.systemTemp.createTempSync('rename_unrelated_');
    addTearDown(() => fixture.deleteSync(recursive: true));
    File('${fixture.path}/pubspec.yaml')
        .writeAsStringSync('name: flutter_arms\nversion: 1.0.0\n');
    final script = File('${fixture.path}/tool/rename.dart')
      ..createSync(recursive: true);
    script.writeAsStringSync(File('tool/rename.dart').readAsStringSync());
    Future<ProcessResult> run() =>
        Process.run(Platform.environment['PROJECT_DART_BIN'] ?? 'dart', [
          'tool/rename.dart',
          '--name',
          'flutter_arms_app',
          '--package',
          'com.example.app',
        ], workingDirectory: fixture.path);
    final first = await run();
    expect(first.exitCode, 0, reason: '${first.stderr}');
    File('${fixture.path}/pubspec.yaml')
        .writeAsStringSync('name: flutter_arms_app\nversion: 2.0.0\n');
    final again = await run();
    expect(again.exitCode, 0, reason: '${again.stderr}');
  });

  test(
    'unrecognized platform identity never gets a completion record',
    () async {
      final fixture = Directory.systemTemp.createTempSync(
        'rename_unknown_identity_',
      );
      addTearDown(() => fixture.deleteSync(recursive: true));
      File('${fixture.path}/pubspec.yaml')
          .writeAsStringSync('name: flutter_arms\n');
      final script = File('${fixture.path}/tool/rename.dart')
        ..createSync(recursive: true);
      script.writeAsStringSync(File('tool/rename.dart').readAsStringSync());
      File('${fixture.path}/android/app/build.gradle.kts')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          'namespace = "com.example.wrong"\napplicationId = "com.example.wrong"\n',
        );
      Future<ProcessResult> run() =>
          Process.run(Platform.environment['PROJECT_DART_BIN'] ?? 'dart', [
            'tool/rename.dart',
            '--name',
            'my_app',
            '--package',
            'com.example.my_app',
          ], workingDirectory: fixture.path);
      final first = await run();
      expect(first.exitCode, isNot(0));
      expect(first.stderr, contains('unexpected identity'));
      expect(
        File('${fixture.path}/.template-identity.json').existsSync(),
        isFalse,
      );
      final again = await run();
      expect(again.exitCode, isNot(0));
      expect(again.stdout, isNot(contains('Already renamed')));
    },
  );

  for (final name in ['../escape', 'foo/bar', 'class', 'foo__bar', 'A']) {
    test('feature name $name is rejected before writing', () async {
      final fixture = Directory.systemTemp.createTempSync('feature_invalid_');
      addTearDown(() => fixture.deleteSync(recursive: true));
      File('${fixture.path}/pubspec.yaml').writeAsStringSync('name: my_app\n');
      final result = await Process.run(
        Platform.environment['PROJECT_DART_BIN'] ?? 'dart',
        [File('tool/gen_feature.dart').absolute.path, '--name', name],
        workingDirectory: fixture.path,
      );
      expect(result.exitCode, isNot(0));
      expect(fixture.listSync().length, 1);
    });
  }
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final projectRoot = _findProjectRoot();

  test('generation bootstraps slang before build_runner', () {
    final script = File('${projectRoot.path}/tool/gen.sh').readAsStringSync();

    expect(script.indexOf('run slang'), greaterThanOrEqualTo(0));
    expect(
      script.indexOf('run slang'),
      lessThan(script.indexOf('run build_runner')),
    );
  });

  test('Retrofit request declares its serialization contract in source', () {
    final request = File(
      '${projectRoot.path}/lib/features/feedback/data/models/'
      'submit_feedback_request.dart',
    ).readAsStringSync();

    expect(request, contains('Map<String, dynamic> toJson();'));
  });

  test('Bash shortcuts resolve Flutter and Dart through project FVM', () async {
    final sdkResolver = File('${projectRoot.path}/tool/_sdk.sh');
    expect(
      sdkResolver.existsSync(),
      isTrue,
      reason: 'tool/_sdk.sh must centralize project SDK selection.',
    );
    expect(
      sdkResolver.readAsStringSync(),
      isNot(contains('FLUTTER_ARMS_')),
      reason: 'SDK overrides must remain valid after template renaming.',
    );

    for (final scriptName in [
      'clean.sh',
      'format.sh',
      'gen.sh',
      'run_dev.sh',
      'run_prod.sh',
      'test.sh',
    ]) {
      final script = File(
        '${projectRoot.path}/tool/$scriptName',
      ).readAsStringSync();
      expect(script, contains(r'source "$ROOT_DIR/tool/_sdk.sh"'));
    }

    final fixture = Directory.systemTemp.createTempSync(
      'flutter_arms_sdk_resolver_',
    );
    addTearDown(() => fixture.deleteSync(recursive: true));
    _write(fixture, '.fvmrc', '{"flutter":"3.44.8"}');
    _write(
      fixture,
      'bin/fvm',
      [
        '#!/usr/bin/env bash',
        'exit 0',
        '',
      ].join('\n'),
    );
    final fakeFvm = File('${fixture.path}/bin/fvm');
    final chmod = await Process.run('chmod', ['+x', fakeFvm.path]);
    expect(chmod.exitCode, 0, reason: '${chmod.stderr}');

    final shellCommand = [
      'source "${sdkResolver.path}"',
      'declare -p DART_CMD FLUTTER_CMD',
    ].join('\n');
    final result = await Process.run(
      'bash',
      ['-c', shellCommand],
      environment: {
        'ROOT_DIR': fixture.path,
        'PROJECT_DART_BIN': '',
        'PROJECT_FLUTTER_BIN': '',
        'PATH': '${fixture.path}/bin:${Platform.environment['PATH']}',
      },
    );

    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, contains('[0]="fvm" [1]="dart"'));
    expect(result.stdout, contains('[0]="fvm" [1]="flutter"'));
  });

  test(
    'production scripts support explicit defines without a local env file',
    () async {
      final fixture = Directory.systemTemp.createTempSync('starter_shell_');
      addTearDown(() => fixture.deleteSync(recursive: true));
      for (final script in ['_sdk.sh', 'run_prod.sh', 'build_prod.sh']) {
        _write(
          fixture,
          'tool/$script',
          File('${projectRoot.path}/tool/$script').readAsStringSync(),
        );
      }
      _write(fixture, 'sdk', '#!/bin/sh\nprintf "%s\\n" "\$@"\n');
      final sdk = '${fixture.path}/sdk';
      await Process.run('chmod', ['+x', sdk]);
      for (final command in [
        ['tool/run_prod.sh'],
        ['tool/build_prod.sh', '--compile-only', 'web'],
      ]) {
        final result = await Process.run(
          '/bin/bash',
          [
            ...command,
            '--dart-define=API_BASE_URL=https://api.compile-check.test',
          ],
          workingDirectory: fixture.path,
          environment: {
            'PROJECT_FLUTTER_BIN': sdk,
            'PROJECT_DART_BIN': sdk,
          },
        );
        expect(result.exitCode, 0, reason: '${result.stderr}');
        expect(
          result.stdout,
          contains('--dart-define=API_BASE_URL=https://api.compile-check.test'),
        );
        expect(result.stdout, isNot(contains('--dart-define-from-file')));
      }
    },
  );

  test('template docs keep manual commands on the pinned FVM SDK', () {
    final readme = File('${projectRoot.path}/README.md').readAsStringSync();
    final templateGuide = File(
      '${projectRoot.path}/docs/ai/TEMPLATE_GUIDE.md',
    ).readAsStringSync();
    final renameScript = File(
      '${projectRoot.path}/tool/rename.dart',
    ).readAsStringSync();

    expect(readme, contains('fvm dart tool/rename.dart'));
    expect(readme, contains('fvm flutter --version'));
    expect(readme, contains('fvm dart run slang'));
    expect(readme, contains('fvm flutter analyze'));
    expect(templateGuide, contains('fvm dart tool/rename.dart'));
    expect(templateGuide, contains('fvm flutter pub get'));
    expect(templateGuide, contains('fvm dart run slang'));
    expect(templateGuide, contains('fvm flutter analyze'));
    expect(renameScript, contains('Without FVM: dart run'));
  });

  for (final guard in ['auth', 'public']) {
    test(
      'feature generator wires 8 source files, translations and $guard route',
      () async {
        final fixture = Directory.systemTemp.createTempSync(
          'feature_generator_',
        );
        addTearDown(() => fixture.deleteSync(recursive: true));
        _write(fixture, 'pubspec.yaml', 'name: my_app\n');
        _write(
          fixture,
          'lib/app/app_router.dart',
          "import 'package:auto_route/auto_route.dart';\npart 'app_router.gr.dart';\n"
              'class AppRouter { late final AuthGuard _authGuard; List<AutoRoute> get routes { return <AutoRoute>[]; } }\n',
        );
        for (final locale in ['en', 'zh']) {
          _write(fixture, 'lib/i18n/$locale.i18n.json', '{}');
        }
        final result = await Process.run('dart', [
          '${projectRoot.path}/tool/gen_feature.dart',
          '--name',
          'audit_probe',
          '--guard',
          guard,
        ], workingDirectory: fixture.path);
        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        final sourceRoot = Directory(
          '${fixture.path}/lib/features/audit_probe',
        );
        expect(
          sourceRoot.listSync(recursive: true).whereType<File>().length,
          8,
        );
        final generated = _readFiles(sourceRoot, extension: '.dart');
        expect(generated, contains('package:my_app/'));
        expect(generated, isNot(contains('UseCase')));
        final router = File(
          '${fixture.path}/lib/app/app_router.dart',
        ).readAsStringSync();
        expect(router, contains("path: '/audit-probe'"));
        expect(router, contains('AuditProbeRoute.page'));
        expect(
          router.contains('guards: <AutoRouteGuard>[_authGuard]'),
          guard == 'auth',
        );
        expect(
          File('${fixture.path}/lib/i18n/en.i18n.json').readAsStringSync(),
          contains('auditProbe'),
        );
        expect(
          Directory(
            '${fixture.path}/test/features/audit_probe',
          ).listSync().length,
          2,
        );
      },
    );
  }

  test(
    'unsupported custom router fails before writing feature files',
    () async {
      final fixture = Directory.systemTemp.createTempSync(
        'feature_custom_router_',
      );
      addTearDown(() => fixture.deleteSync(recursive: true));
      _write(fixture, 'pubspec.yaml', 'name: my_app\n');
      _write(fixture, 'lib/app/app_router.dart', '// custom routing');
      final result = await Process.run('dart', [
        '${projectRoot.path}/tool/gen_feature.dart',
        '--name',
        'audit_probe',
      ], workingDirectory: fixture.path);
      expect(result.exitCode, isNot(0));
      expect(Directory('${fixture.path}/lib/features').existsSync(), isFalse);
      expect(
        File('${fixture.path}/lib/app/app_router.dart').readAsStringSync(),
        '// custom routing',
      );
    },
  );

  test(
    'rename updates derivative-facing names and sorts Dart imports',
    () async {
      final fixture = Directory.systemTemp.createTempSync(
        'flutter_arms_rename_',
      );
      addTearDown(() => fixture.deleteSync(recursive: true));

      _write(
        fixture,
        'pubspec.yaml',
        '''
name: flutter_arms
description: Flutter Arms - Clean Architecture + MVVM template.
''',
      );
      _write(
        fixture,
        'lib/sample.dart',
        '''
import 'package:flutter_arms/core/result/result.dart';

// arch-exempt: sample depends on auth across feature boundaries.
import 'package:flutter_arms/features/auth/auth_notifier.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const devName = 'Flutter Arms Dev';
const prodName = 'Flutter Arms';
''',
      );
      _write(
        fixture,
        'test/sample_test.dart',
        "import 'package:flutter_arms/sample.dart';\n",
      );
      _write(
        fixture,
        'tool/template.dart.txt',
        "import 'package:flutter_arms/core/result/result.dart';\n",
      );
      _write(
        fixture,
        'README.md',
        File('${projectRoot.path}/README.md').readAsStringSync(),
      );
      _write(
        fixture,
        'CHANGELOG.md',
        '- 初始化 Flutter Arms 模板基础架构。\n',
      );
      _write(
        fixture,
        'docs/ai/ARCHITECTURE.md',
        '`package:flutter_arms/core/result/result.dart`\n',
      );
      _write(
        fixture,
        'env/dev.example.json',
        '{"APP_NAME":"Flutter Arms Dev"}',
      );
      _write(fixture, 'env/prod.example.json', '{"APP_NAME":"Flutter Arms"}');
      _write(
        fixture,
        'lib/i18n/en.i18n.json',
        '{"splash":{"title":"Flutter Arms"}}',
      );
      _write(
        fixture,
        'lib/i18n/zh.i18n.json',
        '{"splash":{"title":"Flutter Arms"}}',
      );
      _write(
        fixture,
        'linux/runner/my_application.cc',
        'gtk_header_bar_set_title(header_bar, "flutter_arms");\n'
            'gtk_window_set_title(window, "flutter_arms");\n',
      );
      _write(
        fixture,
        'AGENTS.md',
        '''
<claude-mem-context>
# [flutter_arms] recent context
macOS Flutter Flavor Schemes Incomplete
</claude-mem-context>
# Project rules
Use `package:flutter_arms/core/result/result.dart`.
Keep Core independent of Features.
''',
      );
      _write(
        fixture,
        '.idea/modules.xml',
        r'''<module fileurl="file://$PROJECT_DIR$/flutter_arms.iml" />''',
      );
      _write(
        fixture,
        '.idea/runConfigurations/Flutter_Arms_Dev.xml',
        '<configuration name="Flutter Arms Dev" />',
      );
      _write(
        fixture,
        'macos/Runner/Configs/AppInfo.xcconfig',
        '''
PRODUCT_NAME = flutter_arms
PRODUCT_BUNDLE_IDENTIFIER = com.indiegeeker.flutterArms
PRODUCT_COPYRIGHT = Copyright © 2026 com.indiegeeker. All rights reserved.
''',
      );
      _write(
        fixture,
        'macos/Runner.xcodeproj/project.pbxproj',
        r'''
PRODUCT_BUNDLE_IDENTIFIER = com.indiegeeker.flutterArms;
TEST_HOST = "$(BUILT_PRODUCTS_DIR)/flutter_arms.app/Contents/MacOS/flutter_arms";
''',
      );
      _write(
        fixture,
        'macos/Runner.xcodeproj/xcshareddata/xcschemes/dev.xcscheme',
        'BuildableName = "flutter_arms.app"',
      );
      _write(
        fixture,
        'macos/Runner.xcodeproj/xcshareddata/xcschemes/prod.xcscheme',
        'BuildableName = "flutter_arms.app"',
      );
      _write(
        fixture,
        'tool/rename.dart',
        File('${projectRoot.path}/tool/rename.dart').readAsStringSync(),
      );

      final result = await Process.run(
        'dart',
        [
          'tool/rename.dart',
          '--name',
          'my_app',
          '--package',
          'com.example.my_app',
          '--display',
          'My App',
        ],
        workingDirectory: fixture.path,
      );

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final pubspec = File('${fixture.path}/pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('name: my_app'));
      expect(pubspec, isNot(contains('Flutter Arms')));

      for (final path in [
        'lib/sample.dart',
        'test/sample_test.dart',
        'tool/template.dart.txt',
        'AGENTS.md',
        'docs/ai/ARCHITECTURE.md',
      ]) {
        expect(
          File('${fixture.path}/$path').readAsStringSync(),
          isNot(contains('package:flutter_arms/')),
        );
      }
      expect(
        File('${fixture.path}/CHANGELOG.md').readAsStringSync(),
        '- 初始化 Flutter Arms 模板基础架构。\n',
      );
      for (final path in [
        '.idea/modules.xml',
        '.idea/runConfigurations/Flutter_Arms_Dev.xml',
        'linux/runner/my_application.cc',
        'macos/Runner.xcodeproj/project.pbxproj',
        'macos/Runner.xcodeproj/xcshareddata/xcschemes/dev.xcscheme',
        'macos/Runner.xcodeproj/xcshareddata/xcschemes/prod.xcscheme',
      ]) {
        final source = File('${fixture.path}/$path').readAsStringSync();
        expect(source, isNot(contains('flutter_arms')));
        expect(source, isNot(contains('Flutter Arms')));
      }
      final agents = File('${fixture.path}/AGENTS.md').readAsStringSync();
      expect(agents, isNot(contains('<claude-mem-context>')));
      expect(agents, contains('Keep Core independent of Features.'));

      final sample = File('${fixture.path}/lib/sample.dart').readAsStringSync();
      expect(
        sample.indexOf('package:flutter_riverpod/'),
        lessThan(sample.indexOf('package:my_app/core/')),
      );
      expect(
        sample,
        contains(
          '// arch-exempt: sample depends on auth across feature boundaries.\n'
          "import 'package:my_app/features/auth/auth_notifier.dart';",
        ),
      );

      final readme = File('${fixture.path}/README.md').readAsStringSync();
      expect(
        readme,
        contains('com.example.old_app → com.example.new_app'),
      );
    },
  );

  test('rename rejects Apple bundle IDs containing underscores', () async {
    final fixture = Directory.systemTemp.createTempSync(
      'flutter_arms_rename_bundle_id_',
    );
    addTearDown(() => fixture.deleteSync(recursive: true));
    _write(fixture, 'pubspec.yaml', 'name: flutter_arms\n');
    _write(
      fixture,
      'tool/rename.dart',
      File('${projectRoot.path}/tool/rename.dart').readAsStringSync(),
    );

    final result = await Process.run(
      'dart',
      [
        'tool/rename.dart',
        '--name',
        'my_app',
        '--package',
        'com.example.my_app',
        '--ios-bundle-id',
        'com.example.my_app',
      ],
      workingDirectory: fixture.path,
    );

    expect(result.exitCode, isNot(0));
    expect('${result.stdout}\n${result.stderr}', contains('Apple Bundle ID'));
    expect(
      File('${fixture.path}/pubspec.yaml').readAsStringSync(),
      contains('name: flutter_arms'),
    );
  });
}

Directory _findProjectRoot() {
  var directory = Directory.current.absolute;
  while (!File('${directory.path}/pubspec.yaml').existsSync()) {
    if (directory.parent.path == directory.path) {
      throw StateError('Could not locate the project root.');
    }
    directory = directory.parent;
  }
  return directory;
}

void _write(Directory root, String relativePath, String contents) {
  final file = File('${root.path}/$relativePath');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(contents);
}

String _readFiles(
  Directory root, {
  String? extension,
  Set<String> excludedRelativePaths = const {},
}) {
  return root
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => extension == null || file.path.endsWith(extension))
      .where(
        (file) => !excludedRelativePaths.contains(
          file.path.substring(root.path.length + 1),
        ),
      )
      .map((file) => file.readAsStringSync())
      .join('\n');
}

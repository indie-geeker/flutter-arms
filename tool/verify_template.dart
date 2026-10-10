import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A disposable derived-app acceptance check, never a real project rename.
Future<void> main(List<String> args) async {
  final deviceIndex = args.indexOf('--device');
  if (deviceIndex >= 0 &&
      (deviceIndex + 1 >= args.length ||
          args[deviceIndex + 1].startsWith('--'))) {
    stderr.writeln(
      'Usage: dart tool/verify_template.dart [--builds] [--keep] [--device DEVICE_ID]',
    );
    exitCode = 64;
    return;
  }
  final device = deviceIndex < 0 ? null : args[deviceIndex + 1];
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final suffix = device == null ? '' : '_$stamp';
  final package = device == null
      ? 'com.example.task_notes_app'
      : 'com.example.startercheck$stamp';
  final source = Directory.current.absolute;
  final fixture = Directory.systemTemp.createTempSync('starter_acceptance_');
  final report = File(
    '${source.path}/.artifacts/template-verification/report.txt',
  )..createSync(recursive: true);
  final log = report.openWrite();
  final flutter = Platform.environment['PROJECT_FLUTTER_BIN'] ?? 'flutter';
  final dart =
      Platform.environment['PROJECT_DART_BIN'] ??
      (flutter.contains(Platform.pathSeparator)
          ? '${File(flutter).parent.path}/dart'
          : 'dart');
  final environment = {
    ...Platform.environment,
    'PROJECT_FLUTTER_BIN': flutter,
    'PROJECT_DART_BIN': dart,
  };
  Future<void> run(String executable, List<String> arguments) async {
    stdout.writeln('[verify] ${arguments.take(2).join(' ')}');
    final process = await Process.start(
      executable,
      arguments,
      workingDirectory: fixture.path,
      environment: environment,
    );
    final output = process.stdout.forEach(log.add);
    final errors = process.stderr.forEach(log.add);
    final code = await process.exitCode;
    await Future.wait([output, errors]);
    if (code != 0) {
      throw StateError(
        '${arguments.take(2).join(' ')} exited $code; see ${report.path}',
      );
    }
  }

  var succeeded = false;
  try {
    await copyTemplate(source, fixture);
    log.writeln('Fixture: ${fixture.path}');
    await run(dart, [
      'tool/rename.dart',
      '--name',
      'task_notes_app$suffix',
      '--package',
      package,
      '--display',
      'R&D "Notes"',
    ]);
    await run(flutter, ['pub', 'get']);
    await run(dart, [
      'tool/gen_feature.dart',
      '--name',
      'task_notes',
      '--guard',
      'public',
    ]);
    await run('bash', ['tool/gen.sh']);
    // Generated files follow the selected SDK formatter, then check full analysis.
    await run(dart, ['format', 'lib', 'test', 'integration_test', 'tool']);
    await run(flutter, ['analyze', '--fatal-infos']);
    await run(flutter, ['test', '--reporter', 'expanded']);
    if (args.contains('--builds')) {
      await run('bash', [
        'tool/build_prod.sh',
        '--compile-only',
        'web',
        '--dart-define=API_BASE_URL=https://api.compile-check.test',
      ]);
      await run('bash', [
        'tool/build_prod.sh',
        '--compile-only',
        'apk',
        '--dart-define=API_BASE_URL=https://api.compile-check.test',
      ]);
    }
    if (device != null) {
      final devicesResult = await Process.run(flutter, [
        'devices',
        '--machine',
      ]);
      if (devicesResult.exitCode != 0) {
        throw StateError('Cannot inspect native devices');
      }
      final devices =
          jsonDecode(devicesResult.stdout as String) as List<dynamic>;
      final selected = devices.cast<Map<String, dynamic>>().singleWhere(
        (value) => value['id'] == device,
      );
      final platform = selected['targetPlatform'] as String;
      final android = platform.startsWith('android');
      if (!android && !(platform == 'ios' && selected['emulator'] == true)) {
        throw StateError('Use Android or an iOS Simulator for this smoke test');
      }
      final sdk =
          Platform.environment['ANDROID_HOME'] ??
          Platform.environment['ANDROID_SDK_ROOT'];
      final adb = sdk == null ? 'adb' : '$sdk/platform-tools/adb';
      final pids = <int>{};
      for (final phase in ['seed', 'restore', 'signed-out']) {
        stdout.writeln('[verify] native phase=$phase device=$device');
        final response = File(
          '${fixture.path}/build/integration_response_data.json',
        );
        if (response.existsSync()) response.deleteSync();
        try {
          // `flutter test` uninstalls the app on older SDKs. Drive preserves data.
          await run(flutter, [
            'drive',
            '--driver=tool/native_session_driver.dart',
            '--target=integration_test/native_session_test.dart',
            '-d',
            device,
            '--flavor',
            'dev',
            '--dart-define=NATIVE_SMOKE_PHASE=$phase',
            '--keep-app-running',
          ]);
          final data =
              jsonDecode(response.readAsStringSync()) as Map<String, dynamic>;
          if (data['phase'] != phase || !pids.add(data['pid'] as int)) {
            throw StateError('Expected a new successful process for $phase');
          }
        } finally {
          // Stop only this uniquely renamed fixture; never uninstall or clear data.
          await run(
            android ? adb : 'xcrun',
            android
                ? ['-s', device, 'shell', 'am', 'force-stop', '$package.dev']
                : ['simctl', 'terminate', device, '$package.dev'],
          );
        }
      }
      log.writeln(
        'PASS: native plugin persistence across three process launches on $device. Mock backend; no production signing or real backend proof.',
      );
    }
    succeeded = true;
    log.writeln(
      'PASS: rename → generate → analyze → test${args.contains('--builds') ? ' → Web/Android compile' : ''}. ${device == null ? 'Native runtime not checked.' : 'Selected native Mock flow checked.'} Production signing/backend not verified.',
    );
    stdout.writeln('[verify] Passed. Report: ${report.path}');
  } on Object catch (error) {
    log.writeln('FAIL: $error');
    stderr.writeln(error);
    exitCode = 1;
  } finally {
    await log.flush();
    await log.close();
    if (succeeded && !args.contains('--keep')) {
      fixture.deleteSync(recursive: true);
    } else {
      stdout.writeln('[verify] Retained disposable fixture: ${fixture.path}');
    }
  }
}

/// Copies the working tree, excluding local material even when Git tracks it.
Future<void> copyTemplate(Directory source, Directory destination) async {
  final inventory = await Process.run('git', [
    'ls-files',
    '-co',
    '--exclude-standard',
    '-z',
  ], workingDirectory: source.path);
  if (inventory.exitCode != 0) {
    throw StateError('Run from the template Git checkout');
  }
  const localDirectories = [
    'docs/local/',
    '.artifacts/',
    '.claude/worktrees/',
    'docs/plans/',
    'docs/superpowers/',
  ];
  for (final path in (inventory.stdout as String).split('\u0000').toSet()) {
    if (path.isEmpty ||
        path == '.claude/settings.local.json' ||
        localDirectories.any(path.startsWith)) {
      continue;
    }
    final file = File('${source.path}/$path');
    if (!file.existsSync()) continue;
    final copy = File('${destination.path}/$path');
    copy.parent.createSync(recursive: true);
    file.copySync(copy.path);
  }
}

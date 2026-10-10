// Rename this Flutter template to a new project.
//
// Usage:
//   dart tool/rename.dart \
//     --name my_app \
//     --package com.example.my_app \
//     [--display "My App"] \
//     [--ios-bundle-id com.example.myApp]
//
// Omit flags to be prompted interactively.
// Cross-platform: runs on macOS / Linux / Windows with just the Dart SDK.
// Idempotent: rerunning with the same arguments is a no-op.
// Safe: never deletes a non-empty directory, so overlapping package prefixes
//       (e.g. renaming com.indiegeeker.flutter_arms → com.indiegeeker.my_app)
//       will not remove the freshly created folder.

import 'dart:convert';
import 'dart:io';

const _oldName = 'flutter_arms';
const _oldPackage = 'com.indiegeeker.flutter_arms';
const _oldIosId = 'com.indiegeeker.flutterArms';
const _oldDisplay = 'Flutter Arms';
const _oldCompany = 'com.indiegeeker';

late final Directory _root;

void main(List<String> argv) {
  final flags = _parseFlags(argv);
  _root = _projectRoot();

  final name =
      flags['name'] ?? _ask('Project name (snake_case)', _validateName);
  final pkg =
      flags['package'] ??
      _ask('Android package (e.g. com.example.my_app)', _validatePackage);
  final display = flags['display'] ?? _titleCase(name);
  final iosId = flags['ios-bundle-id'] ?? _toCamelPackage(pkg);

  _validateName(name);
  _validatePackage(pkg);
  _validateIosBundleId(iosId);
  _validateDisplay(display);
  final identity = {
    'name': name,
    'package': pkg,
    'iosBundleId': iosId,
    'display': display,
  };
  _guardAlreadyRenamed(identity);
  final destination = Directory(
    _path('android/app/src/main/kotlin/${pkg.replaceAll('.', '/')}'),
  );
  if (pkg != _oldPackage &&
      destination.existsSync() &&
      destination.listSync().isNotEmpty &&
      File(
        _path(
          'android/app/src/main/kotlin/${_oldPackage.replaceAll('.', '/')}',
        ),
      ).parent.existsSync()) {
    throw _RenameException('Android destination is not empty');
  }
  // Parse source configuration before any edit. Invalid input cannot leave half a rename.
  for (final relative in [
    'env/dev.example.json',
    'env/prod.example.json',
    'env/dev.json',
    'env/prod.json',
    'lib/i18n/en.i18n.json',
    'lib/i18n/zh.i18n.json',
    'web/manifest.json',
  ]) {
    final source = File(_path(relative));
    if (source.existsSync()) jsonDecode(source.readAsStringSync());
  }

  stdout
    ..writeln('')
    ..writeln('[rename] Dart name:        $_oldName -> $name')
    ..writeln('[rename] Android package:  $_oldPackage -> $pkg')
    ..writeln('[rename] iOS/macOS bundle: $_oldIosId -> $iosId')
    ..writeln('[rename] Display name:     $_oldDisplay -> $display')
    ..writeln('');

  _renamePubspec(name, display);
  _renameDartSources(name, display);
  _renameTemplateReferences(name, display);
  _renameEnvironment(display);
  _renameAndroid(pkg, display);
  _renameIos(iosId, display, name);
  _renameMacos(iosId, display, name, pkg);
  _renameLinux(name, display, pkg);
  _renameWindows(name, display, pkg);
  _renameWeb(name, display);
  _verifyRename(identity);
  File(_path(_identityFile)).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({
      'version': 1,
      'identity': identity,
      'fields': _identitySnapshot(),
    })}\n',
  );

  stdout
    ..writeln('')
    ..writeln('[rename] Done. Next:')
    ..writeln('  1) git status                     # review changes')
    ..writeln('  2) tool/clean.sh                  # flutter clean + pub get')
    ..writeln('  3) tool/gen.sh                    # slang + build_runner')
    ..writeln(
      '  4) Replace assets/icon/app_icon.png and assets/splash/logo.png, then:',
    )
    ..writeln('     fvm dart run flutter_launcher_icons')
    ..writeln('     fvm dart run flutter_native_splash:create')
    ..writeln('     # Without FVM: dart run ...');
}

// ---------------------------------------------------------------------------
// Per-platform steps
// ---------------------------------------------------------------------------

void _renamePubspec(String name, String display) {
  _editFile(
    _path('pubspec.yaml'),
    (s) => s
        .replaceFirst(
          RegExp(r'^name:\s*' + RegExp.escape(_oldName), multiLine: true),
          'name: $name',
        )
        .replaceFirstMapped(
          RegExp(r'^description:.*$', multiLine: true),
          (m) =>
              'description: ${jsonEncode(m[0]!.substring(12).trim().replaceAll(_oldDisplay, display))}',
        ),
  );
}

void _renameDartSources(String name, String display) {
  for (final d in ['lib', 'test', 'integration_test']) {
    final dir = Directory(_path(d));
    if (!dir.existsSync()) continue;
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        if (_rel(entity.path).startsWith('test/tool/')) {
          continue;
        }
        _editFile(
          entity.path,
          (s) => _sortImports(
            s
                .replaceAll('package:$_oldName/', 'package:$name/')
                .replaceAll(_oldDisplay, _dartText(display)),
          ),
        );
      }
    }
  }
}

// Replacement and verification share this deliberately limited guidance scope.
Iterable<File> _guidanceFiles() sync* {
  for (final path in [
    'README.md',
    'AGENTS.md',
    'docs/ai/ARCHITECTURE.md',
    'docs/ai/TEMPLATE_GUIDE.md',
    'docs/ai/SECURITY.md',
    'docs/ai/MELOS_DECISION.md',
    'docs/RELEASE_CHECKLIST.md',
    'docs/TEMPLATE_UPGRADE.md',
  ]) {
    final file = File(_path(path));
    if (file.existsSync()) yield file;
  }
  for (final root in ['docs/recipes', '.agents/skills']) {
    yield* _filesUnder(root).where((file) => file.path.endsWith('.md'));
  }
}

Iterable<File> _filesUnder(String relative) {
  final dir = Directory(_path(relative));
  return dir.existsSync()
      ? dir.listSync(recursive: true, followLinks: false).whereType<File>()
      : const <File>[];
}

// Skill metadata is stable template metadata, never an app display-name field.
String _mapGuidanceBody(String source, String Function(String) transform) {
  final frontmatter = RegExp(r'^---\r?\n[\s\S]*?\r?\n---(?:\r?\n|$)')
      .firstMatch(source);
  final end = frontmatter?.end ?? 0;
  return source.substring(0, end) + transform(source.substring(end));
}

void _renameTemplateReferences(String name, String display) {
  for (final file in _guidanceFiles()) {
    _editFile(
      file.path,
      (source) => _mapGuidanceBody(source, (body) {
        var output = body.replaceAll('package:$_oldName/', 'package:$name/');
        if (_rel(file.path) == 'AGENTS.md') {
          output = output.replaceAll(
            RegExp(r'<claude-mem-context>[\s\S]*?</claude-mem-context>\s*'),
            '',
          );
        }
        if (_rel(file.path) == 'README.md') {
          output = output.replaceFirst(
            RegExp(r'^# Flutter Arms\r?$', multiLine: true),
            '# $display',
          );
        }
        return output;
      }),
    );
  }
  for (final file in _filesUnder('tool')) {
    if (_rel(file.path) == 'tool/rename.dart') continue;
    if (!['.dart', '.txt', '.sh'].any(file.path.endsWith)) continue;
    _editFile(
      file.path,
      (s) => s.replaceAll('package:$_oldName/', 'package:$name/'),
    );
  }
  for (final file in _filesUnder(
    '.idea',
  ).where((f) => f.path.endsWith('.xml'))) {
    _editFile(
      file.path,
      (s) =>
          s.replaceAll(_oldName, name).replaceAll(_oldDisplay, _xml(display)),
    );
  }
}

void _renameEnvironment(String display) {
  for (final relativePath in [
    'env/dev.example.json',
    'env/prod.example.json',
    'env/dev.json',
    'env/prod.json',
    'lib/i18n/en.i18n.json',
    'lib/i18n/zh.i18n.json',
  ]) {
    _editFile(
      _path(relativePath),
      (s) =>
          '${const JsonEncoder.withIndent(
            '  ',
          ).convert(_replaceJson(jsonDecode(s), _oldDisplay, display))}\n',
    );
  }
}

void _renameAndroid(String pkg, String display) {
  _editFile(
    _path('android/app/build.gradle.kts'),
    (s) => s
        .replaceAll(_oldPackage, pkg)
        .replaceAll(
          'resValue("string", "app_name", "$_oldDisplay Dev")',
          'resValue("string", "app_name", "${_codeText(display)} Dev")',
        )
        .replaceAll(
          'resValue("string", "app_name", "$_oldDisplay")',
          'resValue("string", "app_name", "${_codeText(display)}")',
        ),
  );
  _editFile(
    _path('android/app/src/main/AndroidManifest.xml'),
    (s) => s.replaceFirst(
      'android:label="$_oldName"',
      'android:label="${_xml(display)}"',
    ),
  );

  final kotlinRoot = Directory(_path('android/app/src/main/kotlin'));
  final oldDir = Directory(
    '${kotlinRoot.path}/${_oldPackage.replaceAll('.', Platform.pathSeparator)}',
  );
  final newDir = Directory(
    '${kotlinRoot.path}/${pkg.replaceAll('.', Platform.pathSeparator)}',
  );

  if (oldDir.existsSync() && oldDir.path != newDir.path) {
    newDir.createSync(recursive: true);
    for (final entity in oldDir.listSync()) {
      final target =
          '${newDir.path}${Platform.pathSeparator}${_basename(entity.path)}';
      entity.renameSync(target);
    }
    _rmdirUpwards(oldDir, stopAt: kotlinRoot);
  }

  final mainActivity = File(
    '${newDir.path}${Platform.pathSeparator}MainActivity.kt',
  );
  if (mainActivity.existsSync()) {
    _editFile(
      mainActivity.path,
      (s) => s.replaceFirst(
        'package $_oldPackage',
        'package $pkg',
      ),
    );
  }
}

void _renameIos(String iosId, String display, String snakeName) {
  _editFile(
    _path('ios/Runner.xcodeproj/project.pbxproj'),
    (s) => s
        .replaceAll(_oldIosId, iosId)
        .replaceAll(_oldDisplay, _codeText(display)),
  );
  _editPlist(_path('ios/Runner/Info.plist'), {
    'CFBundleDisplayName': r'$(APP_DISPLAY_NAME)',
    'CFBundleName': snakeName,
  });
}

void _renameMacos(String iosId, String display, String snakeName, String pkg) {
  _editFile(
    _path('macos/Runner/Configs/AppInfo.xcconfig'),
    (s) => s
        .replaceAll('PRODUCT_NAME = $_oldName', 'PRODUCT_NAME = $snakeName')
        .replaceAll(
          'PRODUCT_BUNDLE_IDENTIFIER = $_oldIosId',
          'PRODUCT_BUNDLE_IDENTIFIER = $iosId',
        )
        .replaceAll(_oldCompany, _companyFromPackage(pkg)),
  );
  _editFile(
    _path('macos/Runner.xcodeproj/project.pbxproj'),
    (s) => s
        .replaceAll(_oldIosId, iosId)
        .replaceAll(_oldName, snakeName)
        .replaceAll(_oldDisplay, _codeText(display)),
  );
  final schemes = Directory(
    _path('macos/Runner.xcodeproj/xcshareddata/xcschemes'),
  );
  if (schemes.existsSync()) {
    for (final scheme in schemes.listSync().whereType<File>()) {
      if (!scheme.path.endsWith('.xcscheme')) continue;
      _editFile(
        scheme.path,
        (s) => s.replaceAll('$_oldName.app', '$snakeName.app'),
      );
    }
  }
  _editPlist(_path('macos/Runner/Info.plist'), {
    'CFBundleDisplayName': r'$(APP_DISPLAY_NAME)',
    'CFBundleName': snakeName,
  });
}

void _renameLinux(String snakeName, String display, String pkg) {
  _editFile(
    _path('linux/CMakeLists.txt'),
    (s) => s
        .replaceAll(
          'set(BINARY_NAME "$_oldName")',
          'set(BINARY_NAME "$snakeName")',
        )
        .replaceAll(
          'set(APPLICATION_ID "$_oldPackage")',
          'set(APPLICATION_ID "$pkg")',
        ),
  );
  _editFile(
    _path('linux/runner/my_application.cc'),
    (s) => s
        .replaceAll('"$_oldDisplay"', jsonEncode(display))
        .replaceAll('"$_oldName"', jsonEncode(display)),
  );
}

void _renameWindows(String snakeName, String display, String pkg) {
  _editFile(
    _path('windows/CMakeLists.txt'),
    (s) => s
        .replaceAll(
          'project($_oldName LANGUAGES CXX)',
          'project($snakeName LANGUAGES CXX)',
        )
        .replaceAll(
          'set(BINARY_NAME "$_oldName")',
          'set(BINARY_NAME "$snakeName")',
        ),
  );
  _editFile(
    _path('windows/runner/main.cpp'),
    (s) => s.replaceAll('L"$_oldName"', 'L${jsonEncode(display)}'),
  );

  final company = _companyFromPackage(pkg);
  final year = DateTime.now().year;
  _editFile(
    _path('windows/runner/Runner.rc'),
    (s) => s
        .replaceFirst(
          'VALUE "CompanyName", "$_oldCompany"',
          'VALUE "CompanyName", "$company"',
        )
        .replaceFirst(
          'VALUE "FileDescription", "$_oldName"',
          'VALUE "FileDescription", "${_rcText(display)}"',
        )
        .replaceFirst(
          'VALUE "InternalName", "$_oldName"',
          'VALUE "InternalName", "$snakeName"',
        )
        .replaceFirst(
          RegExp(r'Copyright \(C\) \d{4} ' + RegExp.escape(_oldCompany)),
          'Copyright (C) $year $company',
        )
        .replaceFirst(
          'VALUE "OriginalFilename", "$_oldName.exe"',
          'VALUE "OriginalFilename", "$snakeName.exe"',
        )
        .replaceFirst(
          'VALUE "ProductName", "$_oldName"',
          'VALUE "ProductName", "${_rcText(display)}"',
        ),
  );
}

void _renameWeb(String snakeName, String display) {
  _editFile(
    _path('web/index.html'),
    (s) => s
        .replaceAll(
          '<title>$_oldName</title>',
          '<title>${_xml(display)}</title>',
        )
        .replaceAll(
          'name="apple-mobile-web-app-title" content="$_oldName"',
          'name="apple-mobile-web-app-title" content="${_xml(display)}"',
        ),
  );
  _editFile(
    _path('web/manifest.json'),
    (s) =>
        '${const JsonEncoder.withIndent('  ').convert(
          _replaceJson(jsonDecode(s), _oldName, display),
        )}\n',
  );
}

const _identityFile = '.template-identity.json';

// Only identity fields are recorded, so unrelated configuration edits do not
// invalidate a completed rename. Missing files/fields still change the snapshot.
Map<String, List<String>> _identitySnapshot() {
  final rules = <String, String>{
    'pubspec.yaml': r'^(?:name|description):.*$',
    'lib/app/app_env.dart': r'^.*appName:.*$',
    'android/app/build.gradle.kts':
        r'^.*(?:namespace|applicationId|resValue\("string", "app_name").*$',
    'android/app/src/main/AndroidManifest.xml': 'android:label="[^"]*"',
    for (final platform in ['ios', 'macos']) ...{
      '$platform/Runner.xcodeproj/project.pbxproj': r'^.*(?:PRODUCT_BUNDLE_IDENTIFIER|APP_DISPLAY_NAME|TEST_HOST|path = .*\.app;).*$',
      '$platform/Runner/Info.plist':
          r'<key>CFBundle(?:DisplayName|Name)</key>\s*<string>[^<]*</string>',
    },
    'macos/Runner/Configs/AppInfo.xcconfig':
        r'^PRODUCT_(?:NAME|BUNDLE_IDENTIFIER|COPYRIGHT)\s*=.*$',
    'linux/CMakeLists.txt': r'^.*set\((?:BINARY_NAME|APPLICATION_ID) .*$',
    'linux/runner/my_application.cc':
        r'^.*gtk_(?:header_bar|window)_set_title.*$',
    'windows/CMakeLists.txt': r'^.*(?:project\(|set\(BINARY_NAME ).*$',
    'windows/runner/main.cpp': r'^.*window.Create\(.*$',
    'windows/runner/Runner.rc': r'^.*VALUE "(?:CompanyName|FileDescription|InternalName|OriginalFilename|ProductName)".*$',
    'web/index.html':
        '<title>[^<]*</title>|<meta name="apple-mobile-web-app-title"[^>]*>',
  };
  for (final file in _filesUnder(
    'android/app/src/main/kotlin',
  ).where((f) => f.path.endsWith('.kt'))) {
    rules[_rel(file.path)] = '^package .*';
  }
  for (final file in _filesUnder(
    'macos/Runner.xcodeproj/xcshareddata/xcschemes',
  ).where((f) => f.path.endsWith('.xcscheme'))) {
    rules[_rel(file.path)] = r'BuildableName\s*=\s*"[^"]*"';
  }
  final fields = <String, List<String>>{};
  for (final entry in rules.entries) {
    final file = File(_path(entry.key));
    if (!file.existsSync()) continue;
    fields[entry.key] = RegExp(
      entry.value,
      multiLine: true,
    ).allMatches(file.readAsStringSync()).map((m) => m[0]!.trim()).toList();
  }
  for (final path in [
    'env/dev.example.json',
    'env/prod.example.json',
    'env/dev.json',
    'env/prod.json',
    'lib/i18n/en.i18n.json',
    'lib/i18n/zh.i18n.json',
    'web/manifest.json',
  ]) {
    final file = File(_path(path));
    if (!file.existsSync()) continue;
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    fields[path] = [
      if (path.startsWith('env/'))
        jsonEncode(json['APP_NAME'])
      else if (path.startsWith('lib/'))
        jsonEncode((json['splash'] as Map?)?['title'])
      else ...[
        jsonEncode(json['name']),
        jsonEncode(json['short_name']),
      ],
    ];
  }
  return {for (final path in fields.keys.toList()..sort()) path: fields[path]!};
}

void _verifyRename(Map<String, String> identity) {
  final name = identity['name']!;
  final residuals = <String>{};
  void expectValues(String path, String pattern, Set<String> allowed) {
    final file = File(_path(path));
    if (!file.existsSync()) return;
    for (final match in RegExp(
      pattern,
      multiLine: true,
    ).allMatches(file.readAsStringSync())) {
      if (!allowed.contains(match[1]!.trim())) {
        residuals.add('$path: unexpected identity ${match[1]}');
      }
    }
  }

  final pkg = identity['package']!;
  final iosId = identity['iosBundleId']!;
  final display = identity['display']!;
  expectValues('pubspec.yaml', r'^name:\s*(\S+)', {name});
  expectValues(
    'android/app/build.gradle.kts',
    r'^\s*(?:namespace|applicationId)\s*=\s*"([^"]*)"',
    {pkg},
  );
  expectValues(
    'android/app/build.gradle.kts',
    r'^\s*resValue\("string", "app_name", (.+)\)',
    {
      '"${_codeText(display)}"',
      '"${_codeText(display)} Dev"',
    },
  );
  expectValues(
    'android/app/src/main/kotlin/${pkg.replaceAll('.', '/')}/MainActivity.kt',
    r'^package\s+(\S+)',
    {pkg},
  );
  for (final platform in ['ios', 'macos']) {
    expectValues(
      '$platform/Runner.xcodeproj/project.pbxproj',
      r'^\s*PRODUCT_BUNDLE_IDENTIFIER\s*=\s*([^;]+);',
      {
        iosId,
        '$iosId.dev',
        '$iosId.RunnerTests',
        '$iosId.dev.RunnerTests',
      },
    );
    expectValues(
      '$platform/Runner.xcodeproj/project.pbxproj',
      r'^\s*APP_DISPLAY_NAME\s*=\s*(.+);',
      {
        '"${_codeText(display)}"',
        '"${_codeText(display)} Dev"',
      },
    );
  }
  expectValues(
    'macos/Runner/Configs/AppInfo.xcconfig',
    r'^PRODUCT_NAME\s*=\s*(.+)$',
    {name},
  );
  expectValues(
    'macos/Runner/Configs/AppInfo.xcconfig',
    r'^PRODUCT_BUNDLE_IDENTIFIER\s*=\s*(.+)$',
    {iosId},
  );
  for (final platform in ['linux', 'windows']) {
    expectValues('$platform/CMakeLists.txt', r'set\(BINARY_NAME "([^"]*)"\)', {
      name,
    });
  }
  expectValues('linux/CMakeLists.txt', r'set\(APPLICATION_ID "([^"]*)"\)', {
    pkg,
  });
  expectValues('windows/CMakeLists.txt', r'project\((\S+) LANGUAGES CXX\)', {
    name,
  });
  expectValues(
    'linux/runner/my_application.cc',
    r'gtk_(?:header_bar|window)_set_title\([^,]+, ("(?:\\.|[^"\\])*")\)',
    {jsonEncode(display)},
  );
  expectValues(
    'windows/runner/main.cpp',
    r'window.Create\((L"(?:\\.|[^"\\])*")',
    {'L${jsonEncode(display)}'},
  );
  expectValues('web/index.html', '<title>([^<]*)</title>', {_xml(display)});
  expectValues(
    'web/index.html',
    'name="apple-mobile-web-app-title" content="([^"]*)"',
    {_xml(display)},
  );
  for (final platform in ['ios', 'macos']) {
    expectValues(
      '$platform/Runner/Info.plist',
      r'<key>CFBundleName</key>\s*<string>([^<]*)</string>',
      {name},
    );
    expectValues(
      '$platform/Runner/Info.plist',
      r'<key>CFBundleDisplayName</key>\s*<string>([^<]*)</string>',
      {r'$(APP_DISPLAY_NAME)'},
    );
  }
  if (name != _oldName) {
    for (final file in [
      ..._guidanceFiles(),
      for (final root in ['lib', 'test', 'integration_test', 'tool'])
        ..._filesUnder(root)
            .where((f) => ['.dart', '.txt', '.sh'].any(f.path.endsWith)),
    ]) {
      final path = _rel(file.path);
      if (path == 'tool/rename.dart' || path.startsWith('test/tool/')) continue;
      _mapGuidanceBody(file.readAsStringSync(), (body) {
        if (body.contains('package:$_oldName/')) {
          residuals.add('$path: package:$_oldName/');
        }
        return body;
      });
    }
  }
  final replacements = {
    _oldPackage: identity['package']!,
    _oldIosId: identity['iosBundleId']!,
    _oldName: name,
    _oldDisplay: identity['display']!,
  };
  for (final field in _identitySnapshot().entries) {
    if (field.key.endsWith('.json')) {
      final expected = jsonEncode(
        field.key.startsWith('env/dev') ? '$display Dev' : display,
      );
      if (field.value.any((value) => value != 'null' && value != expected)) {
        residuals.add('${field.key}: display name does not match the request');
      }
    }
    var value = field.value.join('\n');
    // Remove expected target values first, including targets containing an old
    // prefix. Remaining template tokens indicate an incomplete platform update.
    for (final target in {
      ...replacements.values,
      _codeText(identity['display']!),
      _xml(identity['display']!),
      _rcText(identity['display']!),
      _dartText(identity['display']!),
    }.toList()..sort((a, b) => b.length.compareTo(a.length))) {
      value = value.replaceAll(target, '');
    }
    for (final old in replacements.keys) {
      if (value.contains(old)) residuals.add('${field.key}: $old');
    }
  }
  if (residuals.isNotEmpty) {
    throw _RenameException(
      '[rename] Incomplete rename: ${residuals.join(', ')}',
    );
  }
}

String _sortImports(String source) {
  final lineEnding = source.contains('\r\n') ? '\r\n' : '\n';
  final lines = source.replaceAll('\r\n', '\n').split('\n');
  var cursor = 0;
  var inBlockComment = false;

  while (cursor < lines.length) {
    final trimmed = lines[cursor].trim();
    if (inBlockComment) {
      if (trimmed.contains('*/')) inBlockComment = false;
      cursor++;
      continue;
    }
    if (trimmed.startsWith('/*')) {
      inBlockComment = !trimmed.contains('*/');
      cursor++;
      continue;
    }
    if (trimmed.isEmpty || trimmed.startsWith('//')) {
      cursor++;
      continue;
    }
    break;
  }

  final start = cursor;
  final imports = <({List<String> comments, String directive})>[];
  while (cursor < lines.length) {
    while (cursor < lines.length && lines[cursor].trim().isEmpty) {
      cursor++;
    }

    final commentStart = cursor;
    final comments = <String>[];
    while (cursor < lines.length) {
      final trimmed = lines[cursor].trim();
      if (trimmed.startsWith('//')) {
        comments.add(lines[cursor]);
        cursor++;
      } else if (trimmed.startsWith('/*')) {
        do {
          final commentLine = lines[cursor];
          comments.add(commentLine);
          cursor++;
          if (commentLine.trim().contains('*/')) break;
        } while (cursor < lines.length);
      } else {
        break;
      }
      while (cursor < lines.length && lines[cursor].trim().isEmpty) {
        cursor++;
      }
    }

    if (cursor < lines.length) {
      final trimmed = lines[cursor].trim();
      if (trimmed.startsWith('import ') && trimmed.endsWith(';')) {
        imports.add((comments: comments, directive: trimmed));
        cursor++;
        continue;
      }
    }
    if (comments.isNotEmpty) {
      cursor = commentStart;
    }
    if (imports.isEmpty) {
      return source;
    }
    break;
  }
  if (imports.length < 2) return source;

  String uriOf(String directive) =>
      RegExp("['\"]([^'\"]+)['\"]").firstMatch(directive)?.group(1) ??
      directive;
  int groupOf(String directive) {
    final uri = uriOf(directive);
    if (uri.startsWith('dart:')) return 0;
    if (uri.startsWith('package:')) return 1;
    return 2;
  }

  imports.sort((a, b) {
    final groupComparison = groupOf(
      a.directive,
    ).compareTo(groupOf(b.directive));
    return groupComparison != 0
        ? groupComparison
        : uriOf(a.directive).compareTo(uriOf(b.directive));
  });
  final sorted = <String>[];
  int? previousGroup;
  for (final import in imports) {
    final group = groupOf(import.directive);
    if (previousGroup != null && group != previousGroup) sorted.add('');
    sorted
      ..addAll(import.comments)
      ..add(import.directive);
    previousGroup = group;
  }
  sorted.add('');
  lines.replaceRange(start, cursor, sorted);
  return lines.join(lineEnding);
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Map<String, String> _parseFlags(List<String> argv) {
  final out = <String, String>{};
  for (var i = 0; i < argv.length; i++) {
    final a = argv[i];
    if (!a.startsWith('--')) continue;
    final key = a.substring(2);
    if (i + 1 < argv.length && !argv[i + 1].startsWith('--')) {
      out[key] = argv[++i];
    }
  }
  return out;
}

class _RenameException implements Exception {
  _RenameException(this.message);
  final String message;
  @override
  String toString() => message;
}

String _ask(String prompt, void Function(String) validator) {
  while (true) {
    stdout.write('$prompt: ');
    final v = stdin.readLineSync()?.trim() ?? '';
    try {
      validator(v);
      return v;
    } on _RenameException catch (e) {
      stdout.writeln('  ! ${e.message}');
    }
  }
}

void _validateName(String n) {
  if (!RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$').hasMatch(n) ||
      _dartKeywords.contains(n)) {
    throw _RenameException('Name must be snake_case lowercase (got "$n")');
  }
}

void _validatePackage(String p) {
  if (!RegExp(r'^[a-z][a-zA-Z0-9_]*(\.[a-z][a-zA-Z0-9_]*)+$').hasMatch(p)) {
    throw _RenameException(
      'Package must look like com.example.my_app (got "$p")',
    );
  }
}

void _validateIosBundleId(String value) {
  if (!RegExp(
    r'^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$',
  ).hasMatch(value)) {
    throw _RenameException(
      'Apple Bundle ID must use letters, numbers, hyphens, and dots only '
      '(got "$value")',
    );
  }
}

String _titleCase(String snake) => snake
    .split('_')
    .where((s) => s.isNotEmpty)
    .map((s) => '${s[0].toUpperCase()}${s.substring(1)}')
    .join(' ');

String _toCamelPackage(String pkg) => pkg
    .split('.')
    .map((seg) {
      if (!seg.contains('_')) return seg;
      final parts = seg.split('_').where((p) => p.isNotEmpty).toList();
      if (parts.isEmpty) return seg;
      return parts.first +
          parts
              .skip(1)
              .map((p) => '${p[0].toUpperCase()}${p.substring(1)}')
              .join();
    })
    .join('.');

String _companyFromPackage(String pkg) {
  final parts = pkg.split('.');
  return parts.length >= 2 ? '${parts[0]}.${parts[1]}' : pkg;
}

Directory _projectRoot() {
  var dir = Directory.fromUri(Platform.script).absolute.parent;
  while (!File(
    '${dir.path}${Platform.pathSeparator}pubspec.yaml',
  ).existsSync()) {
    if (dir.parent.path == dir.path) {
      stderr.writeln(
        '[rename] Could not locate project root (no pubspec.yaml found)',
      );
      exit(1);
    }
    dir = dir.parent;
  }
  return dir;
}

void _guardAlreadyRenamed(Map<String, String> identity) {
  final pubspec = File(_path('pubspec.yaml')).readAsStringSync();
  final current = RegExp(
    r'^name:\s*(\S+)',
    multiLine: true,
  ).firstMatch(pubspec)?.group(1);
  final receipt = File(_path(_identityFile));
  if (receipt.existsSync()) {
    final saved =
        jsonDecode(receipt.readAsStringSync()) as Map<String, dynamic>;
    if (saved['version'] != 1 ||
        jsonEncode(saved['identity']) != jsonEncode(identity)) {
      throw _RenameException(
        '[rename] Identity change refused: this project has already been derived with different arguments.',
      );
    }
    if (current != identity['name'] ||
        jsonEncode(saved['fields']) != jsonEncode(_identitySnapshot())) {
      throw _RenameException(
        '[rename] Incomplete or changed identity configuration; inspect $_identityFile and restore matching files before retrying.',
      );
    }
    _verifyRename(identity);
    stdout.writeln(
      '[rename] Already renamed; all identity fields match. No changes.',
    );
    exit(0);
  }
  if (current != _oldName) {
    throw _RenameException(
      '[rename] Incomplete or unrecognized rename: name="$current" without $_identityFile. Restore the template before deriving again.',
    );
  }
}

void _editFile(String path, String Function(String) transform) {
  final f = File(path);
  if (!f.existsSync()) return;
  final before = f.readAsStringSync();
  final after = transform(before);
  if (before == after) return;
  f.writeAsStringSync(after);
  stdout.writeln('  edit  ${_rel(path)}');
}

void _editPlist(String path, Map<String, String> kv) {
  _editFile(path, (s) {
    var out = s;
    for (final entry in kv.entries) {
      final key = RegExp.escape(entry.key);
      final re = RegExp('<key>$key</key>\\s*<string>[^<]*</string>');
      out = out.replaceFirst(
        re,
        '<key>${entry.key}</key>\n\t<string>${_xml(entry.value)}</string>',
      );
    }
    return out;
  });
}

void _rmdirUpwards(Directory leaf, {required Directory stopAt}) {
  var d = leaf;
  while (d.path != stopAt.path) {
    if (!d.existsSync()) break;
    if (d.listSync().isNotEmpty) break;
    d.deleteSync();
    d = d.parent;
  }
}

String _path(String rel) =>
    '${_root.path}${Platform.pathSeparator}${rel.replaceAll('/', Platform.pathSeparator)}';

String _rel(String path) => path.startsWith(_root.path)
    ? path
          .substring(_root.path.length + 1)
          .replaceAll(Platform.pathSeparator, '/')
    : path;

String _basename(String path) {
  final sep = Platform.pathSeparator;
  final i = path.lastIndexOf(sep);
  return i == -1 ? path : path.substring(i + 1);
}

const _dartKeywords = {
  'abstract',
  'as',
  'assert',
  'async',
  'await',
  'base',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'covariant',
  'default',
  'deferred',
  'do',
  'dynamic',
  'else',
  'enum',
  'export',
  'extends',
  'extension',
  'external',
  'factory',
  'false',
  'final',
  'finally',
  'for',
  'Function',
  'get',
  'hide',
  'if',
  'implements',
  'import',
  'in',
  'interface',
  'is',
  'late',
  'library',
  'mixin',
  'new',
  'null',
  'of',
  'on',
  'operator',
  'part',
  'required',
  'rethrow',
  'return',
  'sealed',
  'set',
  'show',
  'static',
  'super',
  'switch',
  'sync',
  'this',
  'throw',
  'true',
  'try',
  'typedef',
  'var',
  'void',
  'when',
  'while',
  'with',
  'yield',
};

void _validateDisplay(String value) {
  if (value.trim().isEmpty ||
      RegExp(r'[\x00-\x1f\x7f]').hasMatch(value) ||
      value.contains(r'$(') ||
      value.contains(r'${')) {
    throw _RenameException(
      'Display name must be nonempty text without controls or build-variable expressions',
    );
  }
}

String _xml(String value) => const HtmlEscape().convert(value);
String _codeText(String value) => jsonEncode(
  value,
).substring(1, jsonEncode(value).length - 1).replaceAll(r'$', r'\$');
String _dartText(String value) =>
    _codeText(value).replaceAll(r'\"', '"').replaceAll("'", r"\'");
String _rcText(String value) =>
    value.replaceAll(r'\', r'\\').replaceAll('"', '""');
Object? _replaceJson(Object? value, String from, String to) {
  if (value is String) return value.replaceAll(from, to);
  if (value is List) {
    return value.map((v) => _replaceJson(v, from, to)).toList();
  }
  if (value is Map<String, dynamic>) {
    return value.map((k, v) => MapEntry(k, _replaceJson(v, from, to)));
  }
  return value;
}

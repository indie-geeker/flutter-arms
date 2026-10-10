import 'dart:convert';
import 'dart:io';

// Standalone preflight also works before pub get and after rename.
// ignore: avoid_relative_lib_imports
import '../lib/app/env_validation.dart';

/// Validates the same define precedence as Flutter; never echoes values/secrets.
void main(List<String> args) {
  try {
    final values = <String, String>{};
    final defines = <String>[];
    for (var i = 0; i < args.length; i++) {
      final arg = args[i];
      if ([
            '--debug',
            '--profile',
            '-t',
            '--target',
            '--flavor',
          ].contains(arg) ||
          arg.startsWith('--target=') ||
          arg.startsWith('--flavor=')) {
        throw const FormatException(
          'Production entry point and mode cannot be overridden',
        );
      }
      String? value(String flag) {
        if (arg.startsWith('$flag=')) return arg.substring(flag.length + 1);
        if (arg == flag && i + 1 < args.length) return args[++i];
        return null;
      }

      final file = value('--dart-define-from-file');
      if (file != null) {
        final json =
            jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;
        values.addAll(
          json.map((key, value) => MapEntry(key, value.toString())),
        );
      }
      final define = value('--dart-define');
      if (define != null) defines.add(define);
    }
    for (final define in defines) {
      final split = define.indexOf('=');
      if (split < 1) throw const FormatException('Expected KEY=VALUE define');
      values[define.substring(0, split)] = define.substring(split + 1);
    }
    validateApiEnvironment(
      baseUrl: values['API_BASE_URL'] ?? '',
      production: true,
      useMockApi: values['USE_MOCK_API'] == 'true',
    );
    stdout.writeln(
      '[prod] Environment preflight passed (backend availability is not checked).',
    );
  } on Object {
    stderr.writeln(
      '[prod] Invalid or missing production configuration. Supply a real HTTPS API_BASE_URL via env/prod.json or explicit dart defines.',
    );
    exitCode = 1;
  }
}

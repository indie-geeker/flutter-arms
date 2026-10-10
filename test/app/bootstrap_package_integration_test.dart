import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bootstrap uses native logical pixels before mounting the app', () {
    final source = File('lib/app/bootstrap.dart').readAsStringSync();
    expect(
      source.indexOf('WidgetsFlutterBinding.ensureInitialized();'),
      lessThan(source.indexOf('runApp(')),
    );
    expect(source, isNot(contains('screen_size_adapter')));
    expect(File('lib/app/app_screen_size_config.dart').existsSync(), isFalse);
  });

  test('docs describe the actual overlay and native layout integration', () {
    final architecture = File('docs/ai/ARCHITECTURE.md').readAsStringSync();
    expect(architecture, contains('SuperOverlayIntegration'));
    expect(architecture, contains('SuperOverlay.dialog'));
    expect(architecture, contains('SuperOverlay.popup'));
    expect(architecture, contains('WidgetsFlutterBinding'));
  });
}

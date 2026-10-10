import 'package:flutter_arms/app/app_env.dart';
import 'package:flutter_test/flutter_test.dart';

AppEnv env(
  String url, {
  AppFlavor flavor = AppFlavor.prod,
  bool mock = false,
}) => AppEnv(
  flavor: flavor,
  appName: 'Test',
  baseUrl: url,
  enableLog: false,
  useMockApi: mock,
);

void main() {
  for (final url in [
    '',
    'garbage',
    'https://',
    'ftp://api.test',
    'https://u:p@api.test',
    'https://api.test?token=x',
    'https://api.test#x',
    'http://api.test',
    'https://example.prod.api',
    'https://localhost',
  ]) {
    test('rejects invalid production endpoint $url', () {
      expect(() => env(url).validate(), throwsFormatException);
    });
  }
  test('real HTTPS backend and dev mock are accepted', () {
    env('https://api.myapp.test/v1').validate(nativeFlavor: 'prod');
    env(
      'https://example.dev.api',
      flavor: AppFlavor.dev,
      mock: true,
    ).validate();
  });
  test('native flavor mismatch and production mock are rejected', () {
    expect(
      () => env('https://api.myapp.test').validate(nativeFlavor: 'dev'),
      throwsFormatException,
    );
    expect(
      () => env('https://api.myapp.test', mock: true).validate(),
      throwsFormatException,
    );
  });
}

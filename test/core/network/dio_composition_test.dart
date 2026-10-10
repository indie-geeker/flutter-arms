import 'package:flutter_arms/app/app_env.dart';
import 'package:flutter_arms/core/network/dio_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'dev transport traverses session tagging before protected mock response',
    () async {
      final container = ProviderContainer(
        overrides: [
          appEnvProvider.overrideWithValue(AppEnv.fromFlavor(AppFlavor.dev)),
        ],
      );
      addTearDown(container.dispose);
      final dio = container.read(dioProvider);
      final response = await dio.get<List<dynamic>>('/feedback/faqs');
      expect(response.data, isNotEmpty);
      expect(response.requestOptions.extra['sessionRevision'], 0);
    },
  );
}

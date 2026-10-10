import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_arms/core/error/error_handler.dart';
import 'package:flutter_arms/core/logger/talker_app_logger.dart';
import 'package:flutter_arms/core/logger/talker_dio_interceptor.dart';
import 'package:flutter_arms/features/auth/presentation/view_models/login_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker/talker.dart';

import '../../helpers/http_adapter.dart';

void main() {
  test('production error sink retains events without exception bodies', () {
    final talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
    final log = TalkerAppLogger(talker, verbose: false);
    log.debug('Disabled');
    log.handle(StateError('SYNTHETIC_SECRET'), StackTrace.current, 'Failure');
    log.error('RequestFailure', {'password': 'SYNTHETIC_SECRET'});
    final output = talker.history
        .map((event) => event.generateTextMessage())
        .join();
    expect(output, contains('Failure'));
    expect(output, isNot(contains('Disabled')));
    expect(output, isNot(contains('SYNTHETIC_SECRET')));
  });

  test(
    'HTTP logs exclude nested secrets, headers, URLs and response bodies',
    () async {
      final talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'));
      addTearDown(() => dio.close(force: true));
      dio.interceptors.add(dioLogInterceptor(TalkerAppLogger(talker)));
      dio.httpClientAdapter = CallbackAdapter(
        (_) => jsonResponse({
          'cause': {'token': 'SYNTHETIC_SECRET'},
        }, 500),
      );
      await expectLater(
        dio.post<dynamic>(
          '/SYNTHETIC_SECRET?access_token=SYNTHETIC_SECRET',
          data: {
            'nested': {'password': 'SYNTHETIC_SECRET'},
          },
          options: Options(
            headers: {'Authorization': 'Bearer SYNTHETIC_SECRET'},
          ),
        ),
        throwsA(isA<DioException>()),
      );
      final output = talker.history
          .map((event) => event.generateTextMessage())
          .join();
      expect(output, contains('status=500'));
      expect(output, isNot(contains('SYNTHETIC_SECRET')));
    },
  );

  test('provider logs never include password state', () {
    final lines = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) lines.add(message);
    };
    addTearDown(() => debugPrint = original);
    final container = ProviderContainer(
      observers: [const AppProviderObserver()],
    );
    addTearDown(container.dispose);
    final sub = container.listen(loginViewModelProvider, (_, _) {});
    addTearDown(sub.close);
    container
        .read(loginViewModelProvider.notifier)
        .updatePassword('SYNTHETIC_SECRET');
    expect(lines.join(), isNot(contains('SYNTHETIC_SECRET')));
  });
}

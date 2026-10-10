import 'dart:async';

import 'package:flutter_arms/core/result/result.dart';
import 'package:flutter_arms/features/auth/application/auth_providers.dart';
import 'package:flutter_arms/features/auth/domain/entities/user.dart';
import 'package:flutter_arms/features/auth/domain/repositories/auth_repository.dart';
import 'package:flutter_arms/features/auth/presentation/view_models/login_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Login extends Mock implements AuthRepository {}

void main() {
  test(
    'completing login after provider disposal does not touch disposed Ref',
    () async {
      final login = _Login();
      final pending = Completer<Result<User>>();
      when(
        () => login.login(
          username: any(named: 'username'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) => pending.future);
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(login)],
      );
      final sub = container.listen(loginViewModelProvider, (_, _) {});
      final vm = container.read(loginViewModelProvider.notifier)
        ..updateUsername('a')
        ..updatePassword('synthetic');
      final result = vm.login();
      sub.close();
      container.dispose();
      pending.complete(
        const Result.success(
          User(id: 'A', name: 'Alice', email: 'a@example.invalid'),
        ),
      );
      await expectLater(result, completes);
    },
  );
}

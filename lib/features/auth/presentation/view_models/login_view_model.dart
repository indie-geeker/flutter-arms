import 'package:flutter_arms/core/error/failure.dart';
import 'package:flutter_arms/core/error/failure_code.dart';
import 'package:flutter_arms/core/result/result.dart';
import 'package:flutter_arms/features/auth/application/auth_providers.dart';
import 'package:flutter_arms/features/auth/presentation/states/login_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'login_view_model.g.dart';

/// 登录页面 ViewModel。
@riverpod
class LoginViewModel extends _$LoginViewModel {
  @override
  LoginState build() {
    return const LoginState();
  }

  /// 更新账号。
  void updateUsername(String value) {
    state = state.copyWith(username: value, error: null);
  }

  /// 更新密码。
  void updatePassword(String value) {
    state = state.copyWith(password: value, error: null);
  }

  /// 执行登录。
  Future<void> login() async {
    if (state.isLoading) return;
    if (state.username.trim().isEmpty || state.password.trim().isEmpty) {
      state = state.copyWith(
        error: const Failure(code: FailureCode.validation),
      );
      return;
    }

    state = state.copyWith(
      isLoading: true,
      error: null,
      isLoginSuccess: false,
    );

    try {
      final result = await ref
          .read(authRepositoryProvider)
          .login(
            username: state.username.trim(),
            password: state.password,
          );
      if (!ref.mounted) return;
      switch (result) {
        case Success():
          state = state.copyWith(
            isLoginSuccess: true,
            password: '',
            error: null,
          );
        case FailureResult(:final failure):
          state = state.copyWith(isLoginSuccess: false, error: failure);
      }
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(error: const Failure(code: FailureCode.unknown));
      }
    } finally {
      if (ref.mounted) state = state.copyWith(isLoading: false);
    }
  }
}

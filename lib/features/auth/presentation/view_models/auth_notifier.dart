import 'package:flutter_arms/features/auth/application/auth_providers.dart';
import 'package:flutter_arms/features/auth/application/auth_session.dart';
import 'package:flutter_arms/features/auth/domain/entities/user.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_notifier.g.dart';

/// A projection of the session, never a second writable authentication flag.
@Riverpod(keepAlive: true)
class AuthNotifier extends _$AuthNotifier {
  @override
  bool build() => ref.watch(authSessionProvider).isAuthenticated;

  Future<void> logout() => ref.read(authRepositoryProvider).logout();
}

@Riverpod(keepAlive: true)
User? currentUser(Ref ref) => ref.watch(authSessionProvider).user;

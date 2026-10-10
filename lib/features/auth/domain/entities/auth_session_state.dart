import 'package:flutter_arms/core/error/failure.dart';
import 'package:flutter_arms/features/auth/domain/entities/user.dart';

/// Public session state deliberately contains no credentials.
final class AuthSessionState {
  const AuthSessionState({required this.revision, this.user, this.error});

  final int revision;
  final User? user;
  final Failure? error;

  bool get isAuthenticated => user != null;
}

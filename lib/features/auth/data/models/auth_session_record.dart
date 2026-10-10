import 'package:flutter_arms/features/auth/data/models/token_model.dart';
import 'package:flutter_arms/features/auth/data/models/user_model.dart';

/// One durable credential/user record. Never log its serialized contents.
final class AuthSessionRecord {
  AuthSessionRecord({required this.token, required this.user}) {
    if (token.accessToken.isEmpty ||
        token.refreshToken.isEmpty ||
        user.id.isEmpty) {
      throw const FormatException('Incomplete auth session');
    }
  }

  factory AuthSessionRecord.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unsupported auth session');
    }
    return AuthSessionRecord(
      token: TokenModel.fromJson(json),
      user: UserModel.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
    );
  }

  final TokenModel token;
  final UserModel user;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'accessToken': token.accessToken,
    'refreshToken': token.refreshToken,
    'user': user.toJson(),
  };

  @override
  String toString() => 'AuthSessionRecord(redacted)';
}

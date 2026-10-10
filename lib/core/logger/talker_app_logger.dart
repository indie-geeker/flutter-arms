import 'package:flutter_arms/app/app_env.dart';
import 'package:flutter_arms/core/logger/app_log.dart';
import 'package:talker/talker.dart';

/// Local diagnostics. Callers supply constant event names, never user data.
/// Raw exception messages and object dumps are deliberately excluded.
final class TalkerAppLogger implements AppLog {
  TalkerAppLogger(this.talker, {this.verbose = true});

  factory TalkerAppLogger.fromEnv(AppEnv env) => TalkerAppLogger(
    Talker(settings: TalkerSettings(useConsoleLogs: true)),
    verbose: env.enableLog,
  );

  final Talker talker;
  final bool verbose;

  String _event(Object message, Object? error) =>
      '${message is String ? message : message.runtimeType}${error == null ? '' : ' (${error.runtimeType})'}';

  @override
  void debug(Object message, [Object? error, StackTrace? stackTrace]) {
    if (verbose) talker.debug(_event(message, error), null, stackTrace);
  }

  @override
  void info(Object message, [Object? error, StackTrace? stackTrace]) {
    if (verbose) talker.info(_event(message, error), null, stackTrace);
  }

  @override
  void warning(Object message, [Object? error, StackTrace? stackTrace]) {
    talker.warning(_event(message, error), null, stackTrace);
  }

  @override
  void error(Object message, [Object? error, StackTrace? stackTrace]) {
    talker.error(_event(message, error), null, stackTrace);
  }

  @override
  void handle(Object error, StackTrace? stackTrace, [String? context]) {
    talker.error(
      '${context ?? 'Unhandled'} (${error.runtimeType})',
      null,
      stackTrace,
    );
  }
}

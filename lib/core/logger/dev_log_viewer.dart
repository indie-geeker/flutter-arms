import 'package:flutter/material.dart';
import 'package:flutter_arms/core/logger/app_logger.dart';
import 'package:flutter_arms/core/logger/talker_app_logger.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:talker_flutter/talker_flutter.dart';

part 'dev_log_viewer.g.dart';

/// Optional debug UI supplied by the current local log adapter.
@riverpod
WidgetBuilder? devLogPage(Ref ref) {
  final logger = ref.watch(appLoggerProvider);
  return logger is TalkerAppLogger
      ? (_) => TalkerScreen(talker: logger.talker)
      : null;
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_arms/app/env_validation.dart';
import 'package:flutter_arms/core/logger/app_log.dart';
import 'package:flutter_arms/i18n/strings.g.dart';

/// Owns one initialization attempt and provides retry without restarting binding.
class StartupGate extends StatefulWidget {
  const StartupGate({
    required this.initialize,
    required this.logger,
    this.release,
    super.key,
  });
  final Future<Widget> Function() initialize;
  final AppLog logger;
  final Future<void> Function()? release;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  Widget? _app;
  bool _failed = false;
  bool _configurationError = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final app = await widget.initialize();
      if (mounted) setState(() => _app = app);
    } on Object catch (error, stack) {
      widget.logger.handle(error, stack, 'StartupFailure');
      if (mounted) {
        setState(() {
          _failed = true;
          _configurationError = error is AppConfigurationException;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    final release = widget.release;
    if (release != null) {
      unawaited(
        release().catchError((Object error, StackTrace stack) {
          widget.logger.handle(error, stack, 'StorageCloseFailure');
        }),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _app ??
      MaterialApp(
        debugShowCheckedModeBanner: false,
        // No temporary Navigator: preserve the URL until the real router mounts.
        builder: (context, child) => Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _failed
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t.startup.title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _configurationError
                                ? t.startup.configuration
                                : t.startup.message,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _start,
                            child: Text(t.common.retry),
                          ),
                        ],
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
          ),
        ),
      );
}

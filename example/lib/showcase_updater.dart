import 'package:flutter/foundation.dart';
import 'package:flutter_app_updater/flutter_app_updater.dart';

/// Exercises the published updater without network, files or native installation.
/// A derived app replaces this source/executor with AppUpdater.fromManifest.
AppUpdater createShowcaseUpdater({
  bool failFirstAttempt = false,
  String installedVersion = '0.1.0',
  Duration duration = const Duration(milliseconds: 600),
}) {
  final action = DownloadPackageAction(
    packageUrl: Uri.parse('https://demo.invalid/flutter-arms.apk'),
    packageType: PackageType.apk,
    packageSizeBytes: 100,
    sha256: List.filled(64, '0').join(),
  );
  return AppUpdater(
    source: UpdateSource.staticManifest(
      manifest: UpdateManifest(
        schemaVersion: 3,
        appId: 'flutter_arms.showcase',
        channel: 'stable',
        releases: [
          UpdateCandidate(
            version: '0.2.0',
            channel: 'stable',
            platform: defaultTargetPlatform,
            releaseNotes:
                'Try progress, cancellation and retry in this offline demo.',
            policy: const UpdatePolicy(),
            actions: [action],
          ),
        ],
      ),
    ),
    selector: UpdateSelector(
      installedVersion: installedVersion,
      platform: defaultTargetPlatform,
      channel: 'stable',
    ),
    executors: [
      _ShowcaseExecutor(failFirstAttempt: failFirstAttempt, duration: duration),
    ],
  );
}

class _ShowcaseExecutor implements StreamingUpdateActionExecutor {
  _ShowcaseExecutor({required this.failFirstAttempt, required this.duration});

  bool failFirstAttempt;
  final Duration duration;

  @override
  bool supports(UpdateAction action) => action is DownloadPackageAction;

  @override
  Future<UpdateActionResult> perform(UpdateAction action) async {
    await for (final event in performStream(action)) {
      if (event is UpdateActionCompleted) return event.result;
    }
    return const UpdateActionResult.failure(
      code: UpdateErrorCode.actionFailed,
      message: 'The demo ended without a result.',
    );
  }

  @override
  Stream<UpdateActionEvent> performStream(
    UpdateAction action, {
    UpdateActionCancelToken? cancelToken,
  }) async* {
    yield UpdateActionStarted(action);
    for (var step = 1; step <= 4; step++) {
      await Future<void>.delayed(
        Duration(microseconds: duration.inMicroseconds ~/ 4),
      );
      if (cancelToken?.isCanceled ?? false) {
        yield const UpdateActionCompleted(
          UpdateActionResult.failure(
            code: UpdateErrorCode.actionCanceled,
            message: 'Demo canceled.',
          ),
        );
        return;
      }
      yield UpdateActionProgress(
        action: action,
        downloadedBytes: step * 25,
        totalBytes: 100,
      );
    }
    if (failFirstAttempt) {
      failFirstAttempt = false;
      yield const UpdateActionCompleted(
        UpdateActionResult.failure(
          code: UpdateErrorCode.packageDownloadFailed,
          message: 'Simulated failure. Retry to finish the demo.',
        ),
      );
    } else {
      yield const UpdateActionCompleted(UpdateActionResult.success());
    }
  }
}

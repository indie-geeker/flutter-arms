import 'package:flutter_app_updater/flutter_app_updater.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_arms_example/showcase_updater.dart';

void main() {
  test(
    'configured installed version skips an already installed release',
    () async {
      final controller = UpdateController(
        updater: createShowcaseUpdater(installedVersion: '0.2.0'),
      );
      addTearDown(controller.dispose);
      await controller.check();
      expect(controller.phase, UpdatePhase.notAvailable);
      expect(controller.canPerform, isFalse);
      expect(controller.actionResult, isNull);
    },
  );

  test('offline checking prepares a release without executing it', () async {
    final controller = UpdateController(updater: createShowcaseUpdater());
    addTearDown(controller.dispose);
    await controller.check();
    expect(controller.phase, UpdatePhase.available);
    expect(controller.update?.candidate.version, '0.2.0');
    expect(controller.actionResult, isNull);
    expect(controller.progress, isNull);
  });

  test(
    'a simulated failure can be retried on the same prepared release',
    () async {
      final controller = UpdateController(
        updater: createShowcaseUpdater(failFirstAttempt: true),
      );
      addTearDown(controller.dispose);
      await controller.check();
      await controller.perform();
      expect(controller.phase, UpdatePhase.failed);
      expect(
        controller.actionResult?.code,
        UpdateErrorCode.packageDownloadFailed,
      );
      await controller.perform();
      expect(controller.phase, UpdatePhase.succeeded);
      expect(controller.actionResult?.file, isNull);
    },
  );

  test(
    'canceling the simulated transfer ends before retry is available',
    () async {
      final controller = UpdateController(updater: createShowcaseUpdater());
      addTearDown(controller.dispose);
      await controller.check();
      final running = controller.perform();
      expect(controller.canDismiss, isFalse);
      expect(controller.canCancel, isTrue);
      controller.cancel();
      await running;
      expect(controller.phase, UpdatePhase.canceled);
      expect(controller.canDismiss, isTrue);
      expect(controller.canPerform, isTrue);
      expect(controller.actionResult?.code, UpdateErrorCode.actionCanceled);
    },
  );
}

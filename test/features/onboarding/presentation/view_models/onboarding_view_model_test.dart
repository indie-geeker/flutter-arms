import 'dart:async';

import 'package:flutter_arms/core/storage/kv_storage.dart';
import 'package:flutter_arms/features/onboarding/presentation/view_models/onboarding_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Storage extends Mock implements KvStorage {}

void main() {
  test(
    'finishing storage after auto-disposal does not access a disposed Ref',
    () async {
      final storage = _Storage();
      final write = Completer<void>();
      when(storage.isOnboardingDone).thenReturn(false);
      when(storage.markOnboardingDone).thenAnswer((_) => write.future);
      final container = ProviderContainer(
        overrides: [kvStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        onboardingViewModelProvider,
        (_, _) {},
      );
      final completion = container
          .read(onboardingViewModelProvider.notifier)
          .complete();
      subscription.close();
      await container.pump();
      write.complete();
      await expectLater(completion, completes);
    },
  );
}

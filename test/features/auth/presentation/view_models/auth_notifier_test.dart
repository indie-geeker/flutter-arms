import 'package:flutter_arms/features/auth/presentation/view_models/auth_notifier.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/auth_harness.dart';

void main() {
  test('complete restored session authenticates and exposes its user', () {
    final h = AuthHarness(signedIn: true);
    addTearDown(h.dispose);
    expect(h.container.read(authProvider), isTrue);
    expect(h.container.read(currentUserProvider)?.id, 'A');
  });

  test('missing session is unauthenticated', () {
    final h = AuthHarness();
    addTearDown(h.dispose);
    expect(h.container.read(authProvider), isFalse);
  });

  test(
    'logout action clears the source session and both projections',
    () async {
      final h = AuthHarness(signedIn: true);
      addTearDown(h.dispose);
      expect(h.container.read(authProvider), isTrue);
      await h.container.read(authProvider.notifier).logout();
      expect(h.container.read(authProvider), isFalse);
      expect(h.container.read(currentUserProvider), isNull);
    },
  );
}

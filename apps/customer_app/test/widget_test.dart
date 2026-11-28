import 'package:customer_app/presentation/view_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

void main() {
  test('the app stores its session under its own key', () {
    final container = ProviderContainer(overrides: appOverrides);
    addTearDown(container.dispose);
    // Constant instances are identical only when their key matches.
    expect(container.read(tokenStoreProvider), same(const SecureTokenStore('stitchlink.customer.refresh')));
  });
}

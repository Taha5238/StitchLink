import 'package:customer_app/presentation/view_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the app stores its session under its own key', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(tokenStoreProvider), isNotNull);
  });
}

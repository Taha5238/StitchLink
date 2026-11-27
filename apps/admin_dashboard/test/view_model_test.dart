import 'package:admin_dashboard/core/api_exception.dart';
import 'package:admin_dashboard/domain/admin_api.dart';
import 'package:admin_dashboard/presentation/view_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  late FakeAuthRepository auth;
  late FakeAdminRepository admin;
  late ProviderContainer container;

  setUp(() {
    auth = FakeAuthRepository();
    admin = FakeAdminRepository();
    container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(auth), adminRepositoryProvider.overrideWithValue(admin)],
    );
    addTearDown(container.dispose);
  });

  SessionViewModel session() => container.read(sessionProvider.notifier);
  SessionState state() => container.read(sessionProvider);

  Future<void> restored() async {
    container.read(sessionProvider);
    await Future<void>.delayed(Duration.zero);
  }

  test('restores a remembered session', () async {
    auth.saved = superAdmin;
    await restored();
    expect(state(), const SessionState.signedIn(superAdmin));
  });

  test('reports a wrong password and stays signed out', () async {
    await restored();
    await session().signIn('admin@example.com', 'nope', remember: false);
    expect(state(), isA<SignedOut>().having((s) => s.error, 'error', contains('Incorrect')));
  });

  test('asks for the second factor and accepts the right code', () async {
    auth.twoFactor = true;
    await restored();
    await session().signIn('admin@example.com', FakeAuthRepository.password, remember: true);
    expect(state(), isA<AwaitingCode>());
    await session().submitCode('000000');
    expect(state(), isA<AwaitingCode>().having((s) => s.error, 'error', isNotNull));
    await session().submitCode('123456');
    expect(state(), isA<SignedIn>());
  });

  test('signs out everywhere when asked', () async {
    auth.saved = superAdmin;
    await restored();
    await session().signOut(everywhere: true);
    expect(auth.loggedOutEverywhere, isTrue);
    expect(state(), isA<SignedOut>());
  });

  test('list state resets the page when filtering and toggles sort order', () {
    final provider = listProvider('orders');
    container.listen(provider, (_, _) {});
    final model = container.read(provider.notifier);
    model.goTo(3);
    model.search('  ali ');
    expect(container.read(provider).page, 1);
    expect(container.read(provider).search, 'ali');
    model.sortBy('name');
    model.sortBy('name');
    expect(container.read(provider).sort, '-name');
    model.filter('status', 'open');
    model.filter('status', '');
    expect(container.read(provider).filters, isEmpty);
  });

  test('a successful command refreshes data; a failed one does not', () async {
    final actions = container.read(actionProvider.notifier);
    expect(await actions.run(Commands.scanDeadlines), isA<ActionSuccess>());
    expect(container.read(dataVersionProvider), 1);
    admin.failure = const ApiException('Not allowed.', details: ['finance']);
    final result = await actions.run(Commands.scanDeadlines);
    expect(result, const ActionResult.failure('Not allowed.\nfinance'));
    expect(container.read(dataVersionProvider), 1);
  });
}

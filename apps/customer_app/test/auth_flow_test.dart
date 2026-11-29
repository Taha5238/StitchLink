import 'package:customer_app/app/app.dart';
import 'package:customer_app/app/router.dart';
import 'package:customer_app/domain/entities.dart';
import 'package:customer_app/domain/repositories.dart';
import 'package:customer_app/presentation/view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';
import 'package:stitchlink_mobile_kit/testing.dart';

const _user = CustomerUser(id: 'c1', fullName: 'Ayesha Khan');
const _password = 'Right-Pass-1';

class _Auth implements AuthRepository {
  CustomerUser? saved;
  bool pending = false;
  final calls = <String>[];

  @override
  Future<LoginOutcome> login(String identifier, String password, {required bool remember}) async {
    if (pending) throw const ApiException('Verify your account.', code: 'verification_required');
    if (password != _password) throw const ApiException('Incorrect details.');
    return const LoggedIn(_user);
  }

  @override
  Future<CustomerUser> completeTwoFactor(String challenge, String code, {required bool remember}) async => _user;

  @override
  Future<OtpInfo> register({
    required String fullName,
    required String password,
    required bool acceptTerms,
    String? phone,
    String? email,
  }) async {
    calls.add('register $fullName $phone');
    return const OtpInfo(destination: '+923001234567', length: 6, resendIn: 2);
  }

  @override
  Future<CustomerUser> registerWithFirebase({
    required String idToken,
    required String fullName,
    String? email,
    String? password,
    required bool acceptTerms,
  }) async {
    calls.add('registerFirebase $fullName');
    return _user;
  }

  @override
  Future<CustomerUser> firebasePhoneLogin(String idToken, {String? fullName, bool remember = true}) async {
    calls.add('firebasePhoneLogin $idToken');
    return _user;
  }

  @override
  Future<CustomerUser> verify(String identifier, String code) async {
    if (code != '123456') throw const ApiException('The code is incorrect.');
    return _user;
  }

  @override
  Future<void> resendCode(String identifier) async => calls.add('resend $identifier');

  @override
  Future<void> forgotPassword(String identifier) async => calls.add('forgot $identifier');

  @override
  Future<void> resetPassword(String identifier, String code, String password) async =>
      calls.add('reset $identifier $code');

  @override
  Future<CustomerUser?> restore() async => saved;

  @override
  Future<void> logout() async => calls.add('logout');
}

class _Content implements ContentRepository {
  @override
  Future<ContentPage> page(String slug) async => ContentPage(title: 'Legal $slug', body: 'Text');
}

class _Launch implements LaunchStore {
  _Launch(this.seen);

  bool seen;

  @override
  Future<bool> seenOnboarding() async => seen;

  @override
  Future<void> markOnboardingSeen() async => seen = true;
}

void main() {
  late _Auth auth;
  late _Launch launch;

  setUp(() {
    auth = _Auth();
    launch = _Launch(true);
  });

  Future<void> start(WidgetTester tester, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          contentRepositoryProvider.overrideWithValue(_Content()),
          launchStoreProvider.overrideWithValue(launch),
          dataRepositoryProvider.overrideWithValue(
            FakeData({
              '/me/profile': {'full_name': 'Ayesha Khan', 'theme': 'light'},
              '/notifications/counts': {'unread': 0, 'total': 0, 'by_category': <String, int>{}},
              '/customers/me/addresses': <Object>[],
              '/services/garments': <Object>[],
              '/orders': <Object>[],
              '/customers/me': {'orders': 0, 'fittings': 0, 'revisions': 0},
            }),
          ),
        ],
        child: const CustomerApp(useGoogleFonts: false),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text).last;
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);

  test('the guard keeps each session state on its own screens', () {
    const signedOut = SessionState.signedOut();
    expect(guard(const SessionState.starting(), '/home'), '/');
    expect(guard(const SessionState.onboarding(), '/'), '/onboarding');
    expect(guard(signedOut, '/home'), '/welcome');
    expect(guard(signedOut, '/register'), isNull);
    expect(guard(const SessionState.signedIn(_user), '/login'), '/home');
    expect(guard(const SessionState.signedIn(_user, isNew: true), '/verify'), '/setup/profile');
    expect(guard(const SessionState.signedIn(_user), '/orders/1'), isNull);
    expect(guard(signedOut, '/legal/terms'), isNull);
  });

  testWidgets('first launch walks through onboarding to the welcome screen', (tester) async {
    launch.seen = false;
    await start(tester);
    expect(find.textContaining('Your Perfect Fit'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tapText(tester, 'Next');
    }
    await tapText(tester, 'Get Started');
    expect(find.text('Create Account'), findsOneWidget);
    expect(launch.seen, isTrue);
  });

  testWidgets('sign in shows server errors, then opens the app', (tester) async {
    await start(tester);
    await tapText(tester, 'Sign In');
    await tapText(tester, 'Sign In');
    expect(find.text('Enter your email or mobile number'), findsOneWidget);
    await tester.enterText(field('Email or Mobile Number'), '03001234567');
    await tester.enterText(field('Password'), 'wrong');
    await tapText(tester, 'Sign In');
    expect(find.text('Incorrect details.'), findsOneWidget);
    await tester.enterText(field('Password'), _password);
    await tapText(tester, 'Sign In');
    expect(find.text('Hi, Ayesha 👋'), findsOneWidget);

    await tapText(tester, 'Profile');
    await tapText(tester, 'Settings');
    await tapText(tester, 'Log Out');
    await tapText(tester, 'Logout');
    expect(auth.calls, contains('logout'));
    expect(find.text('Create Account'), findsOneWidget);
  });

  testWidgets('registration validates, asks for the code and can resend it', (tester) async {
    await start(tester);
    await tapText(tester, 'Create Account');
    await tapText(tester, 'Create Account');
    expect(find.text('Enter your full name'), findsOneWidget);
    await tester.enterText(field('Full Name'), 'Ayesha Khan');
    await tester.enterText(field('Mobile Number'), '03001234567');
    await tester.enterText(field('Password'), _password);
    await tester.enterText(field('Confirm Password'), _password);
    await tapText(tester, 'Create Account');
    expect(find.text('Accept the Terms & Conditions to continue.'), findsOneWidget);
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tapText(tester, 'Create Account');
    expect(find.text('Verify Your Number'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tapText(tester, 'Resend OTP');
    expect(auth.calls, contains('resend +923001234567'));

    await tester.enterText(find.byType(TextField), '000000');
    await tester.pumpAndSettle();
    expect(find.text('The code is incorrect.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    // A new account continues with its profile.
    expect(find.text('Complete Your Profile'), findsOneWidget);
  });

  testWidgets('an unverified account is taken to the code screen', (tester) async {
    auth.pending = true;
    await start(tester);
    await tapText(tester, 'Sign In');
    await tester.enterText(field('Email or Mobile Number'), '03001234567');
    await tester.enterText(field('Password'), _password);
    await tapText(tester, 'Sign In');
    expect(find.text('Verify Your Number'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome to'), findsOneWidget);
  });

  testWidgets('password reset sends the code and the new password', (tester) async {
    await start(tester);
    await tapText(tester, 'Sign In');
    await tapText(tester, 'Forgot Password?');
    await tester.enterText(find.byType(TextField).last, 'a@example.com');
    await tapText(tester, 'Send Code');
    await tester.enterText(field('Verification code'), '654321');
    await tester.enterText(field('New Password'), _password);
    await tester.enterText(field('Confirm New Password'), _password);
    await tapText(tester, 'Update Password');
    expect(auth.calls, containsAll(['forgot a@example.com', 'reset a@example.com 654321']));
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('small phones with large text do not overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester, size: const Size(320, 568));
    for (final step in ['Create Account', 'Terms & Conditions']) {
      await tapText(tester, step);
      expect(tester.takeException(), isNull);
    }
    expect(find.byType(SlSkeleton), findsNothing);
  });
}

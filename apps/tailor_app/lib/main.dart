import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'app/router.dart';
import 'app/spec.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Failed requests show a Retry button instead of retrying silently.
  runApp(ProviderScope(retry: (_, _) => null, overrides: appOverrides, child: const TailorApp()));
}

class TailorApp extends ConsumerWidget {
  const TailorApp({super.key, this.useGoogleFonts = true});

  /// Tests turn this off so they never fetch fonts.
  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ProviderApp(router: ref.watch(routerProvider), useGoogleFonts: useGoogleFonts);
}

/// The app's own settings for the shared providers.
final appOverrides = [
  appSpecProvider.overrideWithValue(tailorSpec),
  apiBaseUrlProvider.overrideWithValue(
    // The Android emulator reaches the development machine at 10.0.2.2.
    const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000/api/v1'),
  ),
  tokenStoreProvider.overrideWithValue(const SecureTokenStore('stitchlink.tailor.refresh')),
  signedInProvider.overrideWith((ref) => ref.watch(sessionProvider) is SignedIn),
];

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'firebase_options.dart';
import 'presentation/view_models.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Failed requests show a Retry button instead of retrying silently.
  runApp(ProviderScope(retry: (_, _) => null, overrides: appOverrides, child: const CustomerApp()));
}

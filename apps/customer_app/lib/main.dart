import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'presentation/view_models.dart';

void main() {
  // Failed requests show a Retry button instead of retrying silently.
  runApp(ProviderScope(retry: (_, _) => null, overrides: appOverrides, child: const CustomerApp()));
}

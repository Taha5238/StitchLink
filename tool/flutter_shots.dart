/// Saves screenshots from a widget test, for comparing screens with the design collages.
/// Imported by the apps' `test/design` suites; compose the results with `tool/contact_sheet.py`.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where screenshots go: `--dart-define=SHOTS=<folder>`.
const shotsFolder = String.fromEnvironment('SHOTS');

/// Test runs draw boxes instead of text unless the fonts are loaded.
Future<void> loadShotFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final folder = '$root/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final name in files) {
      final file = File('$folder/$name');
      if (file.existsSync()) loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }

  await load('MaterialIcons', ['materialicons-regular.otf', 'MaterialIcons-Regular.otf']);
  await load('Roboto', ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf']);
  // The wordmark's serif, where the machine has it.
  final serif = File('C:/Windows/Fonts/georgiab.ttf');
  if (serif.existsSync()) {
    final loader = FontLoader('Georgia')..addFont(Future.value(ByteData.sublistView(serif.readAsBytesSync())));
    await loader.load();
  }
}

/// Writes what is on screen now to `<SHOTS>/<name>.png`.
Future<void> shot(WidgetTester tester, String name) async {
  final view = tester.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.layer! as OffsetLayer;
  final image = await layer.toImage(Offset.zero & view.flutterView.physicalSize);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$shotsFolder/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
}

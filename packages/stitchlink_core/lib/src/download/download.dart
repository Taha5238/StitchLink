/// Saves bytes as a file: a browser download on the web.
library;

export 'download_stub.dart' if (dart.library.js_interop) 'download_web.dart';

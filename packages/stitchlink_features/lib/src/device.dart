import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// A device feature that is unavailable or was refused.
class DeviceException implements Exception {
  const DeviceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What an app asks of the phone.
abstract interface class DeviceActions {
  /// Latitude and longitude. Throws [DeviceException].
  Future<(double, double)> position();
  Future<void> call(String phone);
  Future<void> open(String url);
  Future<void> shareFile(Uint8List bytes, String filename, String mimeType);
  Future<void> shareText(String text);
}

class PluginDeviceActions implements DeviceActions {
  @override
  Future<(double, double)> position() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const DeviceException('Location is turned off on this device.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw const DeviceException('Location permission was not granted.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(timeLimit: Duration(seconds: 15)),
      );
      return (position.latitude, position.longitude);
    } on DeviceException {
      rethrow;
    } catch (_) {
      throw const DeviceException('Your location could not be read.');
    }
  }

  Future<void> _launch(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw const DeviceException('This device cannot open that.');
    }
  }

  @override
  Future<void> call(String phone) => _launch(Uri(scheme: 'tel', path: phone));

  @override
  Future<void> open(String url) => _launch(Uri.parse(url));

  @override
  Future<void> shareFile(Uint8List bytes, String filename, String mimeType) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: mimeType)],
        fileNameOverrides: [filename],
      ),
    );
  }

  @override
  Future<void> shareText(String text) async => SharePlus.instance.share(ShareParams(text: text));
}

final deviceProvider = Provider<DeviceActions>((ref) => PluginDeviceActions());

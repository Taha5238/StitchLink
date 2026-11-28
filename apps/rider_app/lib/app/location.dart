/// While the rider is online the app reports its position, so that nearby trips are offered and
/// customers can follow them. This runs only while the app is open.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../domain/rider_api.dart';

class LocationState {
  const LocationState({this.position, this.problem});

  final (double, double)? position;

  /// Why the position could not be read, to show the rider.
  final String? problem;
}

/// How often the position is sent while online.
final locationIntervalProvider = Provider<Duration>((ref) => const Duration(seconds: 20));

class LocationViewModel extends Notifier<LocationState> {
  Timer? _timer;

  @override
  LocationState build() {
    ref.onDispose(() => _timer?.cancel());
    return const LocationState();
  }

  /// The current position, or null with the reason recorded in the state.
  Future<(double, double)?> current() async {
    try {
      final position = await ref.read(deviceProvider).position();
      if (ref.mounted) state = LocationState(position: position);
      return position;
    } on DeviceException catch (e) {
      if (ref.mounted) state = LocationState(position: state.position, problem: e.message);
      return null;
    }
  }

  Future<void> _report() async {
    final position = await current();
    if (position == null || !ref.mounted) return;
    // A missed report is replaced by the next one.
    ref.read(dataRepositoryProvider).execute(Commands.shareLocation(position.$1, position.$2)).ignore();
  }

  /// Starts or stops reporting to match the rider's availability.
  void share(bool online) {
    if (online == (_timer != null)) return;
    _timer?.cancel();
    _timer = null;
    if (!online) return;
    _timer = Timer.periodic(ref.read(locationIntervalProvider), (_) => _report());
    unawaited(_report());
  }
}

final locationProvider = NotifierProvider<LocationViewModel, LocationState>(LocationViewModel.new);

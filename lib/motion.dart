import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native sensors use landscape coordinates, g and degrees/second.
class MotionService extends ChangeNotifier {
  static const platform = MethodChannel('controlwiiv/device');
  static const events = EventChannel('controlwiiv/motion');
  StreamSubscription<dynamic>? _subscription;
  bool available = false;
  bool enabled = true;
  bool calibrating = false;
  bool haptics = true;
  double sensitivity = 1;
  bool invertYaw = false;
  List<double> acceleration = [0, 0, 1];
  List<double> _rawGyro = [0, 0, 0];
  List<double> _bias = [0, 0, 0];
  int timestamp = 0;
  bool _disposed = false;

  Future<void> initialize() async {
    try {
      final info = await platform.invokeMapMethod<String, dynamic>('info');
      if (_disposed) return;
      available = info?['gyro'] == true && info?['accelerometer'] == true;
      _subscription = events.receiveBroadcastStream().listen(
        (dynamic event) {
          final values = (event as List).cast<num>();
          acceleration = values.take(3).map((v) => v.toDouble()).toList();
          _rawGyro = values.skip(3).take(3).map((v) => v.toDouble()).toList();
          timestamp = values[6].toInt();
        },
        onError: (Object error) {
          available = false;
          if (!_disposed) notifyListeners();
        },
      );
    } on PlatformException {
      available = false;
    } on MissingPluginException {
      available = false;
    }
    if (!_disposed) notifyListeners();
  }

  List<double> get gyro => !available || !enabled || calibrating
      ? [0, 0, 0]
      : List.generate(
          3,
          (i) =>
              (_rawGyro[i] - _bias[i]) *
              sensitivity *
              (i == 1 && invertYaw ? -1 : 1),
        );
  List<double> get accel => available && enabled ? acceleration : [0, 0, 1];

  Future<bool> calibrate() async {
    if (!available || calibrating) return false;
    calibrating = true;
    notifyListeners();
    final sums = [0.0, 0.0, 0.0];
    final samples = <List<double>>[];
    for (var sample = 0; sample < 60; sample++) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
      if (_disposed) return false;
      samples.add(List.of(_rawGyro));
      for (var axis = 0; axis < 3; axis++) {
        sums[axis] += _rawGyro[axis];
      }
    }
    final means = sums.map((v) => v / samples.length).toList();
    final stable = samples.every(
      (sample) => List.generate(
        3,
        (i) => (sample[i] - means[i]).abs() < 3 && means[i].abs() < 8,
      ).every((v) => v),
    );
    if (stable) _bias = means;
    calibrating = false;
    notifyListeners();
    return stable;
  }

  void update({bool? on, double? gain, bool? invert, bool? vibration}) {
    enabled = on ?? enabled;
    sensitivity = gain ?? sensitivity;
    invertYaw = invert ?? invertYaw;
    haptics = vibration ?? haptics;
    notifyListeners();
  }

  void feedback() {
    if (haptics) unawaited(HapticFeedback.selectionClick());
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}

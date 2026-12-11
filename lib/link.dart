import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'motion.dart';

enum LinkStatus { offline, connecting, online }

class PadState {
  final Set<String> buttons = {};
  double lx = 0, ly = 0, rx = 0, ry = 0;
  void clear() {
    buttons.clear();
    lx = ly = rx = ry = 0;
  }

  Map<String, Object> toJson(MotionService motion, int sequence) => {
    'type': 'state',
    'seq': sequence,
    'buttons': buttons.toList(),
    'sticks': [lx, ly, rx, ry],
    'accel': motion.accel,
    'gyro': motion.gyro,
    'motion_us': motion.timestamp,
  };
}

/// adb reverse carries the same bounded TCP stream over USB.
class GamepadLink extends ChangeNotifier {
  GamepadLink(this.motion);
  final MotionService motion;
  final pad = PadState();
  LinkStatus status = LinkStatus.offline;
  String message = 'Listo para conectar';
  String host = '';
  int port = 26761;
  bool usb = false;
  bool cemuActive = false;
  int? latency;
  Socket? _socket;
  StreamSubscription<String>? _incoming;
  Timer? _frames;
  Timer? _watchdog;
  Completer<void>? _handshake;
  int _generation = 0;
  int _sequence = 0;
  int _acknowledged = 0;
  int _lastPong = 0;
  final _clock = Stopwatch()..start();
  bool _disposed = false;

  Future<void> connect({
    required String address,
    required String pin,
    required bool viaUsb,
    int receiverPort = 26761,
  }) async {
    disconnect(notify: false);
    final generation = _generation;
    host = address.trim();
    port = receiverPort;
    usb = viaUsb;
    status = LinkStatus.connecting;
    message = 'Buscando receptor…';
    notifyListeners();
    try {
      final candidate = await Socket.connect(
        usb ? '127.0.0.1' : host,
        port,
        timeout: const Duration(seconds: 5),
      );
      if (_generation != generation || _disposed) {
        candidate.destroy();
        return;
      }
      _socket = candidate;
      candidate.setOption(SocketOption.tcpNoDelay, true);
      _handshake = Completer<void>();
      _incoming = candidate
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) {
              if (_generation != generation) return;
              try {
                final data = jsonDecode(line) as Map<String, dynamic>;
                switch (data['type']) {
                  case 'welcome':
                    if (data['v'] != 1) {
                      throw const FormatException('Versión incompatible');
                    }
                    if (!(_handshake?.isCompleted ?? true)) {
                      _handshake!.complete();
                    }
                  case 'error':
                    final error =
                        data['message'] as String? ?? 'Conexión rechazada';
                    if (!(_handshake?.isCompleted ?? true)) {
                      _handshake!.completeError(StateError(error));
                    } else {
                      disconnect(reason: error);
                    }
                  case 'ack':
                    final ack = data['seq'];
                    if (ack is int &&
                        ack >= _acknowledged &&
                        ack <= _sequence) {
                      _acknowledged = ack;
                    }
                  case 'pong':
                    final sent = data['sent'];
                    if (sent is! int) break;
                    _lastPong = _clock.elapsedMilliseconds;
                    latency = (_lastPong - sent).clamp(0, 9999);
                    cemuActive = data['cemu'] == true;
                    notifyListeners();
                }
              } catch (error) {
                if (!(_handshake?.isCompleted ?? true)) {
                  _handshake!.completeError(error);
                }
              }
            },
            onDone: () => _lost(generation),
            onError: (Object error) => _lost(generation),
          );
      _send({
        'type': 'hello',
        'v': 1,
        'pin': pin,
        'name': 'ControlWiiv Android',
      });
      await _handshake!.future.timeout(const Duration(seconds: 5));
      if (_generation != generation || _disposed) return;
      status = LinkStatus.online;
      message = 'Receptor conectado';
      _lastPong = _clock.elapsedMilliseconds;
      _frames = Timer.periodic(
        const Duration(milliseconds: 16),
        (_) => sendState(),
      );
      _ping();
      _watchdog = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_clock.elapsedMilliseconds - _lastPong > 3000) {
          disconnect(reason: 'Se perdió la conexión. Vuelve a conectar.');
        } else {
          _ping();
        }
      });
      notifyListeners();
    } catch (error) {
      if (_generation != generation || _disposed) return;
      final detail = error is StateError
          ? error.message
          : usb
          ? 'USB no disponible. Ejecuta Conectar-USB.cmd en la PC.'
          : 'No se pudo conectar. Revisa la IP, el receptor y el firewall.';
      disconnect(reason: detail);
    }
  }

  void _lost(int generation) {
    if (_generation != generation || _disposed) return;
    if (!(_handshake?.isCompleted ?? true)) {
      _handshake!.completeError(StateError('El receptor cerró la conexión'));
    } else {
      disconnect(reason: 'Receptor desconectado. Vuelve a conectar.');
    }
  }

  void _send(Map<String, Object> packet) {
    try {
      _socket?.write('${jsonEncode(packet)}\n');
    } on SocketException {
      disconnect(reason: 'Se perdió la conexión');
    }
  }

  void _ping() => _send({'type': 'ping', 'sent': _clock.elapsedMilliseconds});
  void sendState() {
    if (status != LinkStatus.online || _sequence - _acknowledged >= 6) return;
    _send(pad.toJson(motion, ++_sequence));
  }

  void releaseAll() {
    pad.clear();
    sendState();
  }

  void disconnect({String reason = 'Listo para conectar', bool notify = true}) {
    _generation++;
    _frames?.cancel();
    _watchdog?.cancel();
    pad.clear();
    if (_socket != null && status == LinkStatus.online) {
      try {
        _socket!.write('${jsonEncode(pad.toJson(motion, ++_sequence))}\n');
      } on SocketException {
        /* Receiver watchdog also releases inputs. */
      }
    }
    unawaited(_incoming?.cancel());
    _incoming = null;
    _socket?.destroy();
    _socket = null;
    status = LinkStatus.offline;
    message = reason;
    latency = null;
    cemuActive = false;
    _sequence = _acknowledged = 0;
    if (notify && !_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    disconnect(notify: false);
    super.dispose();
  }
}

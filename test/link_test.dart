import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:control_wiiv/link.dart';
import 'package:control_wiiv/motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('TCP handshake, input acknowledgement, pong and peer disconnect', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final motion = MotionService();
    final link = GamepadLink(motion);
    Socket? peer;
    final sawA = Completer<void>();
    final connection = server.listen((socket) {
      peer = socket;
      socket
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            final data = jsonDecode(line) as Map<String, dynamic>;
            if (data['type'] == 'hello') {
              expect(data['pin'], '123456');
              socket.write('${jsonEncode({'type': 'welcome', 'v': 1})}\n');
            } else if (data['type'] == 'state') {
              if ((data['buttons'] as List).contains('A') && !sawA.isCompleted) {
                sawA.complete();
              }
              socket.write(
                '${jsonEncode({'type': 'ack', 'seq': data['seq']})}\n',
              );
            } else if (data['type'] == 'ping') {
              socket.write(
                '${jsonEncode({'type': 'pong', 'sent': data['sent'], 'cemu': true})}\n',
              );
            }
          });
    });
    await link.connect(
      address: '127.0.0.1',
      pin: '123456',
      viaUsb: false,
      receiverPort: server.port,
    );
    expect(link.status, LinkStatus.online);
    link.pad.buttons.add('A');
    link.sendState();
    await sawA.future.timeout(const Duration(seconds: 2));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(link.cemuActive, isTrue);
    expect(link.latency, isNotNull);
    peer!.destroy();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(link.status, LinkStatus.offline);
    expect(link.pad.buttons, isEmpty);
    link.dispose();
    motion.dispose();
    await connection.cancel();
    await server.close();
  });

  test('incorrect PIN is surfaced without starting the input timer', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final peers = <Socket>[];
    final subscription = server.listen((socket) {
      peers.add(socket);
      socket.listen(
        (_) => socket.write(
          '${jsonEncode({'type': 'error', 'message': 'PIN incorrecto'})}\n',
        ),
      );
    });
    final motion = MotionService();
    final link = GamepadLink(motion);
    await link.connect(
      address: '127.0.0.1',
      pin: '000000',
      viaUsb: false,
      receiverPort: server.port,
    );
    expect(link.status, LinkStatus.offline);
    expect(link.message, 'PIN incorrecto');
    link.dispose();
    motion.dispose();
    for (final peer in peers) {
      peer.destroy();
    }
    await subscription.cancel();
    await server.close();
  });
}

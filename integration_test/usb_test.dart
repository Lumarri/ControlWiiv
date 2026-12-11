
import 'package:control_wiiv/controller_page.dart';
import 'package:control_wiiv/link.dart';
import 'package:control_wiiv/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('real Android -> USB -> Windows -> DSU', (tester) async {
    await app.main();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('connection-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cable USB'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('pin-field')), '654321');
    await tester.tap(find.byKey(const ValueKey('connect-submit')));
    await tester.pumpAndSettle();
    final page = tester.widget<ControllerPage>(find.byType(ControllerPage));
    for (
      var attempt = 0;
      attempt < 50 && page.link.status != LinkStatus.online;
      attempt++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    expect(page.link.status, LinkStatus.online, reason: page.link.message);
    expect(page.motion.available, isTrue);
    expect(page.motion.timestamp, greaterThan(0));
    // Hold four fingers: movement, camera, shield and action simultaneously.
    final left = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('stick-left'))),
      pointer: 1,
    );
    await left.moveBy(const Offset(35, -20));
    final right = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('stick-right'))),
      pointer: 2,
    );
    await right.moveBy(const Offset(-30, 15));
    final shield = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('button-ZL'))),
      pointer: 3,
    );
    final action = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('button-A'))),
      pointer: 4,
    );
    await Future<void>.delayed(const Duration(milliseconds: 700));
    await tester.pump();
    expect(page.link.pad.buttons, containsAll(['A', 'ZL']));
    expect(page.link.pad.lx, greaterThan(.3));
    expect(page.link.pad.rx, lessThan(-.3));
    await action.up();
    await shield.up();
    await left.up();
    await right.up();
    for (final id in [
      'B',
      'X',
      'Y',
      'L',
      'R',
      'ZR',
      'PLUS',
      'MINUS',
      'L3',
      'R3',
      'UP',
      'DOWN',
      'LEFT',
      'RIGHT',
      'HOME',
    ]) {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey('button-$id'))),
      );
      await Future<void>.delayed(const Duration(milliseconds: 110));
      await gesture.up();
      await tester.pump();
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await tester.pump();
    expect(page.link.cemuActive, isTrue);
    expect(page.link.latency, isNotNull);
    page.link.disconnect();
    await tester.pumpAndSettle();
    expect(page.link.pad.buttons, isEmpty);
  });
}

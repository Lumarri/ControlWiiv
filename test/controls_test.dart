import 'package:control_wiiv/controls.dart';
import 'package:control_wiiv/controller_page.dart';
import 'package:control_wiiv/link.dart';
import 'package:control_wiiv/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('sticks and buttons remain independent with multiple fingers', (
    tester,
  ) async {
    var stick = Offset.zero;
    var held = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              SizedBox(
                width: 160,
                height: 160,
                child: AnalogStick(
                  label: 'stick',
                  onStart: () {},
                  onChanged: (v) => stick = v,
                ),
              ),
              SizedBox(
                width: 80,
                height: 80,
                child: PadButton(label: 'A', onChanged: (v) => held = v),
              ),
            ],
          ),
        ),
      ),
    );
    final move = await tester.startGesture(
      tester.getCenter(find.byType(AnalogStick)),
      pointer: 1,
    );
    await move.moveBy(const Offset(40, -40));
    final button = await tester.startGesture(
      tester.getCenter(find.byType(PadButton)),
      pointer: 2,
    );
    expect(held, isTrue);
    expect(stick.dx, greaterThan(.6));
    expect(stick.dy, greaterThan(.6));
    await button.cancel();
    expect(held, isFalse);
    expect(stick.distance, greaterThan(.9));
    await move.up();
    expect(stick, Offset.zero);
  });

  testWidgets('second finger cannot release a button held by the first', (
    tester,
  ) async {
    var held = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 90,
            height: 90,
            child: PadButton(label: 'ZR', onChanged: (v) => held = v),
          ),
        ),
      ),
    );
    final center = tester.getCenter(find.byType(PadButton));
    final one = await tester.startGesture(center, pointer: 1);
    final two = await tester.startGesture(center, pointer: 2);
    await two.up();
    expect(held, isTrue);
    await one.cancel();
    expect(held, isFalse);
  });

  testWidgets('connection validates PIN and supports USB without an IP', (
    tester,
  ) async {
    final motion = MotionService();
    final link = GamepadLink(motion);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => ConnectionDialog(host: '', usb: true, link: link),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('host-field')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('connect-submit')));
    await tester.pump();
    expect(
      find.text('Introduce los 6 dígitos que ves en Windows'),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const ValueKey('pin-field')), '123456');
    await tester.tap(find.byKey(const ValueKey('connect-submit')));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectionDialog), findsNothing);
    link.dispose();
    motion.dispose();
  });

  for (final size in [
    const Size(800, 360),
    const Size(1000, 450),
    const Size(640, 320),
  ]) {
    testWidgets('controller fits landscape $size and releases on pause', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final motion = MotionService()..haptics = false;
      final link = GamepadLink(motion);
      await tester.pumpWidget(
        MaterialApp(
          home: ControllerPage(link: link, motion: motion),
        ),
      );
      await tester.pump();
      final press = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('button-A'))),
      );
      expect(link.pad.buttons, contains('A'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(link.pad.buttons, isEmpty);
      expect(link.status, LinkStatus.offline);
      await press.up();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(const SizedBox());
      link.dispose();
      motion.dispose();
    });
  }
}

// Documentation renderer: flutter test tools/capture_ui_test.dart
// No phone, connection, PIN or network data is captured by this renderer.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:control_wiiv/main.dart';
import 'package:control_wiiv/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> main() async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('render documentation views from the Flutter interface', (
    tester,
  ) async {
    final flutterRoot =
        Platform.environment['FLUTTER_ROOT'] ??
        const String.fromEnvironment('FLUTTER_SDK');
    if (flutterRoot.isEmpty) {
      throw StateError(
        'Set FLUTTER_ROOT or --dart-define=FLUTTER_SDK=path/to/flutter',
      );
    }
    final fonts = '$flutterRoot/bin/cache/artifacts/material_fonts';
    await tester.runAsync(() async {
      for (final entry in {
        'sans-serif': 'roboto-regular.ttf',
        'MaterialIcons': 'materialicons-regular.otf',
      }.entries) {
        final loader = FontLoader(entry.key)
          ..addFont(
            File('$fonts/${entry.value}')
                .readAsBytes()
                .then(ByteData.sublistView),
          );
        await loader.load();
      }
    });
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      MotionService.platform,
      (call) async {
        if (call.method == 'info') return {'gyro': true, 'accelerometer': true};
        if (call.method == 'load') return {'haptics': false};
        return null;
      },
    );
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('controlwiiv/motion'),
      (call) async => null,
    );
    tester.view.physicalSize = const Size(1000, 620);
    tester.view.devicePixelRatio = 1;
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: boundaryKey, child: const ControlWiivApp()),
    );
    await tester.pumpAndSettle();
    final directory = Directory('docs/screenshots')
      ..createSync(recursive: true);
    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final result = await boundary.toImage(pixelRatio: 1.6);
        final bytes = (await result.toByteData(
          format: ui.ImageByteFormat.png,
        ))!;
        await File('${directory.path}/$name.png')
            .writeAsBytes(bytes.buffer.asUint8List());
        result.dispose();
        debugPrint('Rendered docs/screenshots/$name.png');
      });
    }

    await tester.tap(find.byKey(const ValueKey('connection-open')));
    await tester.pumpAndSettle();
    await capture('connection-wifi');
    await tester.tap(find.text('Cable USB'));
    await tester.pumpAndSettle();
    await capture('connection-usb');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await capture('settings');
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

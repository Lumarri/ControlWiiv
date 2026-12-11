import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'controller_page.dart';
import 'link.dart';
import 'motion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const ControlWiivApp());
}

class ControlWiivApp extends StatefulWidget {
  const ControlWiivApp({super.key});
  @override
  State<ControlWiivApp> createState() => _ControlWiivAppState();
}

class _ControlWiivAppState extends State<ControlWiivApp> {
  final motion = MotionService();
  late final link = GamepadLink(motion);
  @override
  void dispose() {
    link.dispose();
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ControlWiiv',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xff0a1017),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff71e1d1),
        brightness: Brightness.dark,
        surface: const Color(0xff141f2b),
      ),
      fontFamily: 'sans-serif',
    ),
    home: ControllerPage(link: link, motion: motion),
  );
}

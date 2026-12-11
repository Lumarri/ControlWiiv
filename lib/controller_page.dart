import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'controls.dart';
import 'link.dart';
import 'motion.dart';

class ControllerPage extends StatefulWidget {
  const ControllerPage({super.key, required this.link, required this.motion});
  final GamepadLink link;
  final MotionService motion;
  @override
  State<ControllerPage> createState() => _ControllerPageState();
}

class _ControllerPageState extends State<ControllerPage>
    with WidgetsBindingObserver {
  int _epoch = 0;
  double _deadZone = .12;
  String _savedHost = '';
  bool _savedUsb = false;
  GamepadLink get link => widget.link;
  MotionService get motion => widget.motion;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(motion.initialize());
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final prefs = await MotionService.platform
          .invokeMapMethod<String, dynamic>('load');
      if (!mounted) return;
      setState(() {
        _savedHost = prefs?['host'] as String? ?? '';
        _savedUsb = prefs?['usb'] == true;
        _deadZone = (prefs?['deadZone'] as num? ?? .12).toDouble().clamp(
          0,
          .35,
        );
      });
      motion.update(
        on: prefs?['motion'] != false,
        gain: (prefs?['gain'] as num? ?? 1).toDouble(),
        invert: prefs?['invert'] == true,
        vibration: prefs?['haptics'] != false,
      );
    } on PlatformException {
      /* Defaults remain usable. */
    } on MissingPluginException {
      /* Widget tests have no Android device. */
    }
  }

  Future<void> _save() async {
    try {
      await MotionService.platform.invokeMethod<void>('save', {
        'host': _savedHost,
        'usb': _savedUsb,
        'deadZone': _deadZone,
        'motion': motion.enabled,
        'gain': motion.sensitivity,
        'invert': motion.invertYaw,
        'haptics': motion.haptics,
      });
    } on PlatformException {
      /* Preferences are optional. */
    } on MissingPluginException {
      /* No native preferences in widget tests. */
    }
  }

  void _resetControls() {
    link.releaseAll();
    setState(() => _epoch++);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _resetControls();
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      link.disconnect(reason: 'App en pausa. Vuelve a conectar.');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _connection() async {
    _resetControls();
    final result = await showDialog<ConnectionOptions>(
      context: context,
      builder: (context) =>
          ConnectionDialog(host: _savedHost, usb: _savedUsb, link: link),
    );
    if (result == null || !mounted) return;
    _savedHost = result.host;
    _savedUsb = result.usb;
    unawaited(_save());
    await link.connect(
      address: result.host,
      pin: result.pin,
      viaUsb: result.usb,
    );
    if (mounted && link.status == LinkStatus.offline) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(link.message)));
    }
  }

  Future<void> _settings() async {
    _resetControls();
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('Ajusta tu mando'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Giroscopio'),
                    subtitle: Text(
                      motion.available
                          ? 'Apuntado y santuarios de movimiento'
                          : 'Este teléfono no tiene giroscopio disponible',
                    ),
                    value: motion.enabled && motion.available,
                    onChanged: motion.available
                        ? (v) => updateDialog(() => motion.update(on: v))
                        : null,
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('Sensibilidad de movimiento')),
                      Text(
                        '${motion.sensitivity.toStringAsFixed(1)}×',
                        style: const TextStyle(color: mint),
                      ),
                    ],
                  ),
                  Slider(
                    value: motion.sensitivity.clamp(.3, 2.5),
                    min: .3,
                    max: 2.5,
                    divisions: 22,
                    onChanged: (v) =>
                        updateDialog(() => motion.update(gain: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Invertir giro horizontal'),
                    value: motion.invertYaw,
                    onChanged: (v) =>
                        updateDialog(() => motion.update(invert: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Vibración al tocar'),
                    subtitle: const Text('Respuesta táctil de los botones'),
                    value: motion.haptics,
                    onChanged: (v) =>
                        updateDialog(() => motion.update(vibration: v)),
                  ),
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Zona muerta de las palancas'),
                      ),
                      Text(
                        '${(_deadZone * 100).round()}%',
                        style: const TextStyle(color: mint),
                      ),
                    ],
                  ),
                  Slider(
                    value: _deadZone,
                    min: 0,
                    max: .35,
                    divisions: 35,
                    onChanged: (v) => updateDialog(() => _deadZone = v),
                  ),
                  const Text(
                    'Si el apuntado deriva, deja el teléfono quieto y pulsa Calibrar en la pantalla del mando.',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Listo'),
            ),
          ],
        ),
      ),
    );
    if (mounted) setState(() => _epoch++);
    unawaited(_save());
  }

  Future<void> _help() async {
    _resetControls();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Del celular a Hyrule'),
        content: const SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Text(
              '1. Abre Iniciar-Receptor.cmd en Windows. Verás la IP de la PC y un PIN.\n\n'
              '2. Sin router: activa el hotspot del celular y conecta la PC a él. En Conectar elige Wi-Fi / hotspot, escribe la IP de la PC y el PIN. Tu internet móvil sigue funcionando.\n\n'
              '3. Por cable: habilita Depuración USB en Android, autoriza la PC y ejecuta Conectar-USB.cmd. Elige USB e introduce el PIN. No necesitas activar anclaje USB.\n\n'
              '4. Cemu → Options → Input settings → Wii U GamePad → + → DSUController. IP: 127.0.0.1, puerto: 26760. Añade Controller 1.\n\n'
              '5. Asigna cada botón y ambas palancas tocando el mando. Activa Use motion en los ajustes del controlador y guarda el perfil.\n\n'
              'El receptor debe permanecer abierto. El giroscopio necesita un sensor físico. La vibración es táctil; no recibe rumble del juego. Bluetooth directo no está incluido.',
              style: TextStyle(height: 1.5),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Widget _button(
    String id,
    double x,
    double y,
    double w,
    double h, {
    String? label,
    String? caption,
    Color color = mint,
    bool round = false,
    IconData? icon,
  }) => Positioned(
    left: x,
    top: y,
    width: w,
    height: h,
    child: PadButton(
      key: ValueKey('button-$id'),
      label: label ?? id,
      caption: caption,
      color: color,
      round: round,
      icon: icon,
      onChanged: (pressed) {
        if (pressed) {
          link.pad.buttons.add(id);
          motion.feedback();
        } else {
          link.pad.buttons.remove(id);
        }
        link.sendState();
      },
    ),
  );

  Widget _stick(bool left, double x, double y) => Positioned(
    left: x,
    top: y,
    width: 148,
    height: 148,
    child: AnalogStick(
      key: ValueKey(left ? 'stick-left' : 'stick-right'),
      label: left ? 'Palanca de movimiento' : 'Palanca de cámara',
      deadZone: _deadZone,
      onStart: motion.feedback,
      onChanged: (value) {
        if (left) {
          link.pad.lx = value.dx;
          link.pad.ly = value.dy;
        } else {
          link.pad.rx = value.dx;
          link.pad.ry = value.dy;
        }
        link.sendState();
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 14, 0),
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  const Icon(
                    Icons.sports_esports_outlined,
                    color: mint,
                    size: 27,
                  ),
                  const SizedBox(width: 9),
                  const Text(
                    'CONTROL',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      fontSize: 16,
                    ),
                  ),
                  const Text(
                    'WIIV',
                    style: TextStyle(
                      color: mint,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      fontSize: 16,
                    ),
                  ),
                  const Spacer(),
                  AnimatedBuilder(
                    animation: link,
                    builder: (context, _) => TextButton.icon(
                      key: const ValueKey('connection-open'),
                      onPressed: _connection,
                      icon: Icon(
                        link.status == LinkStatus.online
                            ? (link.usb ? Icons.usb : Icons.wifi)
                            : Icons.link,
                        size: 18,
                        color: link.status == LinkStatus.online ? mint : muted,
                      ),
                      label: Text(
                        link.status == LinkStatus.online
                            ? '${link.usb ? 'USB' : 'Wi-Fi'}  ·  ${link.latency ?? '–'} ms'
                            : link.status == LinkStatus.connecting
                            ? 'Conectando…'
                            : 'Conectar',
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _help,
                    tooltip: 'Cómo conectar',
                    icon: const Icon(
                      Icons.help_outline,
                      size: 21,
                      color: muted,
                    ),
                  ),
                  IconButton(
                    onPressed: _settings,
                    tooltip: 'Ajustes',
                    icon: const Icon(Icons.tune, size: 22, color: muted),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: 1000,
                  height: 350,
                  child: KeyedSubtree(
                    key: ValueKey(_epoch),
                    child: Stack(
                      children: [
                        _button(
                          'ZL',
                          24,
                          8,
                          114,
                          48,
                          caption: 'FIJAR / ESCUDO',
                        ),
                        _button('L', 150, 8, 84, 48, caption: 'RUNAS'),
                        _button('R', 766, 8, 84, 48, caption: 'LANZAR'),
                        _button('ZR', 862, 8, 114, 48, caption: 'ARCO'),
                        _button('MINUS', 359, 12, 62, 42, label: '−'),
                        _button('PLUS', 579, 12, 62, 42, label: '+'),
                        _stick(true, 38, 84),
                        const Positioned(
                          left: 58,
                          top: 240,
                          width: 108,
                          child: Center(
                            child: Text(
                              'MOVER',
                              style: TextStyle(
                                color: muted,
                                letterSpacing: 2,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                        _button('L3', 60, 275, 104, 47, caption: 'AGACHARSE'),
                        _button(
                          'UP',
                          247,
                          154,
                          48,
                          48,
                          icon: Icons.keyboard_arrow_up,
                        ),
                        _button(
                          'LEFT',
                          195,
                          206,
                          48,
                          48,
                          icon: Icons.keyboard_arrow_left,
                        ),
                        _button(
                          'RIGHT',
                          299,
                          206,
                          48,
                          48,
                          icon: Icons.keyboard_arrow_right,
                        ),
                        _button(
                          'DOWN',
                          247,
                          258,
                          48,
                          48,
                          icon: Icons.keyboard_arrow_down,
                        ),
                        const Positioned(
                          left: 247,
                          top: 206,
                          width: 48,
                          height: 48,
                          child: Center(
                            child: Icon(
                              Icons.add,
                              size: 22,
                              color: Color(0xff3b5362),
                            ),
                          ),
                        ),
                        const Positioned(
                          left: 409,
                          top: 63,
                          width: 182,
                          height: 144,
                          child: CustomPaint(painter: CrestPainter()),
                        ),
                        const Positioned(
                          left: 360,
                          top: 209,
                          width: 280,
                          child: Column(
                            children: [
                              Text(
                                'BREATH OF THE WILD',
                                style: TextStyle(
                                  color: Color(0xffd5e0e7),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 2,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'TU AVENTURA, EN TUS MANOS',
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 9,
                                  letterSpacing: 2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 420,
                          top: 259,
                          width: 160,
                          height: 37,
                          child: AnimatedBuilder(
                            animation: motion,
                            builder: (context, _) => TextButton.icon(
                              onPressed: !motion.available || motion.calibrating
                                  ? null
                                  : () async {
                                      final messenger = ScaffoldMessenger.of(
                                        context,
                                      );
                                      final ok = await motion.calibrate();
                                      if (mounted) {
                                        messenger.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              ok ? 'Giroscopio calibrado' : 'Mantén el teléfono quieto y vuelve a calibrar.',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              icon: Icon(
                                motion.available
                                    ? Icons.screen_rotation_alt
                                    : Icons.sensors_off,
                                size: 16,
                              ),
                              label: Text(
                                motion.calibrating
                                    ? 'No lo muevas…'
                                    : motion.available
                                    ? 'Calibrar'
                                    : 'Sin giroscopio',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                        _button(
                          'HOME',
                          473,
                          304,
                          54,
                          37,
                          icon: Icons.home_outlined,
                        ),
                        _stick(false, 648, 177),
                        const Positioned(
                          left: 667,
                          top: 331,
                          width: 110,
                          child: Center(
                            child: Text(
                              'CÁMARA',
                              style: TextStyle(
                                color: muted,
                                letterSpacing: 2,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                        _button(
                          'X',
                          855,
                          79,
                          60,
                          60,
                          round: true,
                          color: const Color(0xffa4d5f2),
                        ),
                        _button(
                          'Y',
                          789,
                          144,
                          60,
                          60,
                          round: true,
                          color: const Color(0xffd5c598),
                        ),
                        _button(
                          'A',
                          921,
                          144,
                          60,
                          60,
                          round: true,
                          color: mint,
                        ),
                        _button(
                          'B',
                          855,
                          209,
                          60,
                          60,
                          round: true,
                          color: const Color(0xffeeaa9e),
                        ),
                        _button('R3', 837, 285, 103, 47, caption: 'CATALEJO'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: link,
            builder: (context, _) => Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 7),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: link.status == LinkStatus.online
                          ? mint
                          : const Color(0xffd1a76b),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      link.status == LinkStatus.online
                          ? 'Receptor conectado  ·  ${link.cemuActive ? 'Cemu recibiendo' : 'Esperando a Cemu'}'
                          : link.message,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: muted, fontSize: 10),
                    ),
                  ),
                  const Text(
                    'Wii U GamePad  /  DSU',
                    style: TextStyle(color: muted, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class ConnectionOptions {
  const ConnectionOptions(this.host, this.pin, this.usb);
  final String host, pin;
  final bool usb;
}

class ConnectionDialog extends StatefulWidget {
  const ConnectionDialog({
    super.key,
    required this.host,
    required this.usb,
    required this.link,
  });
  final String host;
  final bool usb;
  final GamepadLink link;
  @override
  State<ConnectionDialog> createState() => _ConnectionDialogState();
}

class _ConnectionDialogState extends State<ConnectionDialog> {
  final _form = GlobalKey<FormState>();
  late final _host = TextEditingController(text: widget.host);
  final _pin = TextEditingController();
  late bool _usb = widget.usb;
  @override
  void dispose() {
    _host.dispose();
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Conecta tu PC'),
    content: SizedBox(
      width: 490,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    label: Text('Wi-Fi / hotspot'),
                    icon: Icon(Icons.wifi),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text('Cable USB'),
                    icon: Icon(Icons.usb),
                  ),
                ],
                selected: {_usb},
                onSelectionChanged: (v) => setState(() => _usb = v.first),
              ),
              const SizedBox(height: 18),
              Text(
                _usb
                    ? 'Ejecuta Conectar-USB.cmd en Windows. Depuración USB debe estar activada y la PC autorizada.'
                    : 'Activa el hotspot de tu celular y conecta la PC a él. Abre Iniciar-Receptor.cmd y copia la IP que aparece.',
                style: const TextStyle(fontSize: 13, color: muted, height: 1.4),
              ),
              const SizedBox(height: 14),
              if (!_usb) ...[
                TextFormField(
                  key: const ValueKey('host-field'),
                  controller: _host,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'IP de la computadora',
                    hintText: 'Ej. 192.168.43.120',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Escribe la IP que muestra el receptor'
                      : null,
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const ValueKey('pin-field'),
                controller: _pin,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                  labelText: 'PIN del receptor',
                  hintText: '6 dígitos',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v?.length == 6
                    ? null
                    : 'Introduce los 6 dígitos que ves en Windows',
              ),
              const SizedBox(height: 12),
              const Text(
                'El mando viaja por la conexión local. No necesita una cuenta ni un router.',
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      if (widget.link.status != LinkStatus.offline)
        TextButton(
          onPressed: () {
            widget.link.disconnect();
            Navigator.pop(context);
          },
          child: const Text('Desconectar'),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const ValueKey('connect-submit'),
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(
              context,
              ConnectionOptions(_host.text.trim(), _pin.text, _usb),
            );
          }
        },
        child: const Text('Conectar'),
      ),
    ],
  );
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

const mint = Color(0xff71e1d1);
const muted = Color(0xff8295a5);

/// Raw pointer listeners let each finger independently hold a control.
class PadButton extends StatefulWidget {
  const PadButton({
    super.key,
    required this.label,
    required this.onChanged,
    this.color = mint,
    this.round = false,
    this.icon,
    this.caption,
  });
  final String label;
  final String? caption;
  final ValueChanged<bool> onChanged;
  final Color color;
  final bool round;
  final IconData? icon;
  @override
  State<PadButton> createState() => _PadButtonState();
}

class _PadButtonState extends State<PadButton> {
  final Set<int> _pointers = {};
  void _down(PointerDownEvent event) {
    if (!mounted) return;
    final wasEmpty = _pointers.isEmpty;
    setState(() => _pointers.add(event.pointer));
    if (wasEmpty) widget.onChanged(true);
  }

  void _up(PointerEvent event) {
    if (!mounted) return;
    if (!_pointers.remove(event.pointer)) return;
    setState(() {});
    if (_pointers.isEmpty) widget.onChanged(false);
  }

  @override
  Widget build(BuildContext context) {
    final pressed = _pointers.isNotEmpty;
    return Semantics(
      label: widget.caption == null
          ? widget.label
          : '${widget.label}, ${widget.caption}',
      button: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 65),
          decoration: BoxDecoration(
            color: pressed
                ? widget.color.withValues(alpha: .27)
                : const Color(0xff182532),
            borderRadius: BorderRadius.circular(widget.round ? 100 : 17),
            border: Border.all(
              color: pressed ? widget.color : const Color(0xff354554),
              width: 1.5,
            ),
            boxShadow: pressed
                ? [
                    BoxShadow(
                      color: widget.color.withValues(alpha: .12),
                      blurRadius: 16,
                    ),
                  ]
                : [],
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null)
                    Icon(
                      widget.icon,
                      color: pressed ? widget.color : const Color(0xffc5d3dd),
                      size: 25,
                    )
                  else
                    Text(
                      widget.label,
                      maxLines: 1,
                      style: TextStyle(
                        color: widget.color,
                        fontSize: widget.round ? 27 : 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (widget.caption != null)
                    Text(
                      widget.caption!,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 9,
                        color: muted,
                        letterSpacing: .7,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AnalogStick extends StatefulWidget {
  const AnalogStick({
    super.key,
    required this.label,
    required this.onChanged,
    required this.onStart,
    this.deadZone = .12,
  });
  final String label;
  final ValueChanged<Offset> onChanged;
  final VoidCallback onStart;
  final double deadZone;
  @override
  State<AnalogStick> createState() => _AnalogStickState();
}

class _AnalogStickState extends State<AnalogStick> {
  int? _pointer;
  Offset _position = Offset.zero;
  void _update(Offset local, double size) {
    if (!mounted) return;
    final radius = size * .31;
    var value = (local - Offset(size / 2, size / 2)) / radius;
    if (value.distance > 1) value /= value.distance;
    setState(() => _position = value);
    final distance = value.distance;
    final filtered = distance <= widget.deadZone
        ? Offset.zero
        : value /
              distance *
              ((distance - widget.deadZone) / (1 - widget.deadZone));
    widget.onChanged(Offset(filtered.dx, -filtered.dy));
  }

  void _release(PointerEvent event) {
    if (!mounted) return;
    if (_pointer != event.pointer) return;
    _pointer = null;
    setState(() => _position = Offset.zero);
    widget.onChanged(Offset.zero);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = math.min(constraints.maxWidth, constraints.maxHeight);
      return Semantics(
        label: widget.label,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            if (_pointer != null) return;
            _pointer = event.pointer;
            widget.onStart();
            _update(event.localPosition, size);
          },
          onPointerMove: (event) {
            if (_pointer == event.pointer) _update(event.localPosition, size);
          },
          onPointerUp: _release,
          onPointerCancel: _release,
          child: CustomPaint(
            painter: _StickPainter(_position, _pointer != null),
            child: SizedBox(width: size, height: size),
          ),
        ),
      );
    },
  );
}

class _StickPainter extends CustomPainter {
  _StickPainter(this.position, this.active);
  final Offset position;
  final bool active;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    canvas.drawCircle(
      center,
      radius - 3,
      Paint()..color = const Color(0xff0d1822),
    );
    canvas.drawCircle(
      center,
      radius - 3,
      Paint()
        ..color = const Color(0xff334957)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(
      center,
      radius * .69,
      Paint()
        ..color = const Color(0xff1c2e3b)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final lines = Paint()
      ..color = const Color(0xff38515c)
      ..strokeWidth = 2;
    for (var i = 0; i < 4; i++) {
      final angle = math.pi / 2 * i;
      final vector = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + vector * radius * .83,
        center + vector * radius * .91,
        lines,
      );
    }
    final thumb = center + position * size.shortestSide * .31;
    canvas.drawCircle(
      thumb + const Offset(0, 4),
      radius * .41,
      Paint()..color = Colors.black.withValues(alpha: .35),
    );
    canvas.drawCircle(
      thumb,
      radius * .41,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff354d5c), Color(0xff1a2b38)],
        ).createShader(Rect.fromCircle(center: thumb, radius: radius * .41)),
    );
    canvas.drawCircle(
      thumb,
      radius * .41,
      Paint()
        ..color = active ? mint : const Color(0xff5b7684)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(thumb, 4, Paint()..color = active ? mint : muted);
  }

  @override
  bool shouldRepaint(_StickPainter old) =>
      old.position != position || old.active != active;
}

class CrestPainter extends CustomPainter {
  const CrestPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final paint = Paint()
      ..color = mint.withValues(alpha: .26)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(c, size.width * .37, paint);
    canvas.drawCircle(
      c,
      size.width * .43,
      paint..color = mint.withValues(alpha: .08),
    );
    for (var i = 0; i < 12; i++) {
      final v = Offset(math.cos(i * math.pi / 6), math.sin(i * math.pi / 6));
      canvas.drawLine(
        c + v * size.width * .37,
        c + v * size.width * .41,
        paint..color = mint.withValues(alpha: .22),
      );
    }
    final triangle = Path()
      ..moveTo(c.dx, c.dy - 27)
      ..lineTo(c.dx + 30, c.dy + 24)
      ..lineTo(c.dx - 30, c.dy + 24)
      ..close();
    canvas.drawPath(
      triangle,
      paint
        ..color = mint.withValues(alpha: .7)
        ..strokeWidth = 1.6,
    );
    canvas.drawLine(
      Offset(c.dx - 15, c.dy - 1.5),
      Offset(c.dx + 15, c.dy - 1.5),
      paint,
    );
    canvas.drawLine(
      Offset(c.dx - 15, c.dy - 1.5),
      Offset(c.dx, c.dy + 24),
      paint,
    );
    canvas.drawLine(
      Offset(c.dx + 15, c.dy - 1.5),
      Offset(c.dx, c.dy + 24),
      paint,
    );
  }

  @override
  bool shouldRepaint(CrestPainter oldDelegate) => false;
}

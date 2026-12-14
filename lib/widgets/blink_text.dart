import 'package:flutter/material.dart';

/// লেখা blink (fade in/out) করে, Laravel এর "blink-text" এর মতো
class BlinkText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final Duration duration;

  const BlinkText(
      this.text, {
        super.key,
        this.style,
        this.duration = const Duration(milliseconds: 700),
      });

  @override
  State<BlinkText> createState() => _BlinkTextState();
}

class _BlinkTextState extends State<BlinkText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration)
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.15, end: 1.0).animate(_c),
      child: Text(widget.text, style: widget.style),
    );
  }
}
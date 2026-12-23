import 'package:flutter/material.dart';

import '../app/theme.dart';

class PulsingStatusBeacon extends StatefulWidget {
  final String label;
  final Color dotColor;
  final TextStyle? style;

  const PulsingStatusBeacon({
    super.key,
    required this.label,
    this.dotColor = AppTheme.accent,
    this.style,
  });

  @override
  State<PulsingStatusBeacon> createState() => _PulsingStatusBeaconState();
}

class _PulsingStatusBeaconState extends State<PulsingStatusBeacon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _animation = Tween<double>(
      begin: 0.4,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            return Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.dotColor,
                boxShadow: [
                  BoxShadow(
                    color: widget.dotColor.withValues(
                      alpha: 0.4 * _animation.value + 0.2,
                    ),
                    blurRadius: 8 * _animation.value,
                    spreadRadius: 2 * _animation.value,
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(width: 7),
        Text(
          widget.label,
          style:
              widget.style ??
              TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: widget.dotColor,
                letterSpacing: 0.6,
              ),
        ),
      ],
    );
  }
}

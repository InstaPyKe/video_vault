import 'package:flutter/material.dart';

import '../app/theme.dart';

class GradientBorderContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final LinearGradient? borderGradient;
  final LinearGradient? backgroundGradient;
  final Color? backgroundColor;
  final double borderWidth;
  final List<BoxShadow>? boxShadow;

  const GradientBorderContainer({
    super.key,
    required this.child,
    this.borderRadius = 18.0,
    this.padding = const EdgeInsets.all(16.0),
    this.borderGradient,
    this.backgroundGradient,
    this.backgroundColor,
    this.borderWidth = 1.2,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveBorderGradient =
        borderGradient ??
        const LinearGradient(
          colors: [Color(0xFF8B7CFF), Color(0xFF33436B), Color(0xFF1E284A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );

    final effectiveBackgroundGradient =
        backgroundGradient ??
        const LinearGradient(
          colors: [Color(0xFF161F38), Color(0xFF11172A)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: effectiveBorderGradient,
        boxShadow: boxShadow,
      ),
      padding: EdgeInsets.all(borderWidth),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: backgroundColor ?? AppTheme.cardColor,
          gradient: backgroundColor == null
              ? effectiveBackgroundGradient
              : null,
          borderRadius: BorderRadius.circular(borderRadius - borderWidth),
        ),
        child: child,
      ),
    );
  }
}

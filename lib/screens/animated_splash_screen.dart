import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/navigation.dart';
import '../app/theme.dart';

/// Interactive cyber particle for the live wallpaper background
class _CyberParticle {
  double x;
  double y;
  double vx;
  double vy;
  double radius;
  Color color;
  double alpha;

  _CyberParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
    required this.color,
    required this.alpha,
  });
}

/// Touch ripple impulse for interactive live wallpaper effect
class _TouchRipple {
  final Offset position;
  final double createdAt; // in seconds
  _TouchRipple(this.position, this.createdAt);
}

class AnimatedSplashScreen extends StatefulWidget {
  const AnimatedSplashScreen({super.key});

  @override
  State<AnimatedSplashScreen> createState() => _AnimatedSplashScreenState();
}

class _AnimatedSplashScreenState extends State<AnimatedSplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _loopController;
  late AnimationController _fadeController;

  final List<_CyberParticle> _particles = [];
  final List<_TouchRipple> _ripples = [];
  final Random _random = Random();

  double _elapsedTime = 0.0;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    // 60fps continuous tick loop for particles and rotating rings
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..addListener(_onTick);
    _loopController.repeat();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();

    _initParticles();
    _checkInitialSession();
  }

  Future<void> _checkInitialSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasEntered = prefs.getBool('has_entered_studio') ?? false;
      if (hasEntered && mounted) {
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted && !_hasNavigated) {
            _navigateToApp();
          }
        });
      }
    } catch (_) {}
  }

  void _initParticles() {
    const particleColors = [
      AppTheme.accentCyan,
      AppTheme.accent,
      Color(0xFF8A2BE2),
      Color(0xFF00FFA3),
      Colors.white,
    ];

    for (int i = 0; i < 48; i++) {
      _particles.add(
        _CyberParticle(
          x: _random.nextDouble(),
          y: _random.nextDouble(),
          vx: (_random.nextDouble() - 0.5) * 0.035,
          vy: (_random.nextDouble() - 0.5) * 0.035,
          radius: 1.2 + _random.nextDouble() * 2.8,
          color: particleColors[_random.nextInt(particleColors.length)],
          alpha: 0.35 + _random.nextDouble() * 0.55,
        ),
      );
    }
  }

  void _onTick() {
    _elapsedTime += 0.016;
    // Animation loop runs continuously without auto-navigation
    if (mounted) {
      setState(() {});
    }
  }

  void _navigateToApp() async {
    if (_hasNavigated) return;
    _hasNavigated = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('has_entered_studio', true);
    } catch (_) {}

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const MainNavigationScaffold(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _handleTouch(Offset localPosition, Size size) {
    if (size.width == 0 || size.height == 0) return;
    final normX = localPosition.dx / size.width;
    final normY = localPosition.dy / size.height;

    // Spawn ripple
    _ripples.add(_TouchRipple(localPosition, _elapsedTime));
    if (_ripples.length > 5) {
      _ripples.removeAt(0);
    }

    // Nudge particles near touch
    for (var p in _particles) {
      final dx = p.x - normX;
      final dy = p.y - normY;
      final dist = sqrt(dx * dx + dy * dy);
      if (dist < 0.25 && dist > 0.01) {
        final force = (0.25 - dist) * 0.08;
        p.vx += (dx / dist) * force;
        p.vy += (dy / dist) * force;
      }
    }
  }

  @override
  void dispose() {
    _loopController.removeListener(_onTick);
    _loopController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF070B14),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanDown: (details) => _handleTouch(details.localPosition, size),
        onPanUpdate: (details) => _handleTouch(details.localPosition, size),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Live Animated Wallpaper Canvas (Particles, Auroras, Constellations)
            CustomPaint(
              size: size,
              painter: _LiveWallpaperPainter(
                particles: _particles,
                ripples: _ripples,
                time: _elapsedTime,
              ),
            ),

            // 2. Main Live Studio HUD Overlay
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 24,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 20),

                    // Title with Big Neon Shader
                    _buildHeroTitle(),

                    const Spacer(),

                    // Center Cyber Vault Core with Rotating Rings
                    _buildVaultCore(),

                    const Spacer(),

                    // Bottom Big "ENTER STUDIO" Action Button
                    _buildBottomActions(),

                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVaultCore() {
    final ringRotation = _elapsedTime * 0.8;
    final innerRotation = -_elapsedTime * 1.4;
    final pulseScale = 1.0 + sin(_elapsedTime * 3.5) * 0.04;

    return Center(
      child: SizedBox(
        width: 200,
        height: 200,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Outer Rotating Gyro Ring (Clockwise)
            Transform.rotate(
              angle: ringRotation,
              child: CustomPaint(
                size: const Size(200, 200),
                painter: _CyberRingPainter(
                  color: AppTheme.accentCyan.withValues(alpha: 0.65),
                  dashCount: 8,
                  radius: 94,
                  strokeWidth: 2.2,
                ),
              ),
            ),

            // Inner Rotating Gyro Ring (Counter-Clockwise)
            Transform.rotate(
              angle: innerRotation,
              child: CustomPaint(
                size: const Size(160, 160),
                painter: _CyberRingPainter(
                  color: const Color(0xFF8A2BE2).withValues(alpha: 0.75),
                  dashCount: 6,
                  radius: 72,
                  strokeWidth: 2.0,
                ),
              ),
            ),

            // Glowing Heartbeat Halo
            Transform.scale(
              scale: pulseScale,
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppTheme.accentCyan.withValues(alpha: 0.4),
                      const Color(0xFF8A2BE2).withValues(alpha: 0.25),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

            // Center Cyber Vault Emblem with App Logo (Interactive tap to enter)
            GestureDetector(
              onTap: _navigateToApp,
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.accentCyan.withValues(alpha: 0.85),
                    width: 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.accentCyan.withValues(alpha: 0.5),
                      blurRadius: 28,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    width: 90,
                    height: 90,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroTitle() {
    return Column(
      children: [
        // Name: VIDEO VAULT STUDIO in Big, Bold, Clean Typography
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [
              Color(0xFF00F2FE),
              Color(0xFF4FACFE),
              Color(0xFFC084FC),
              Color(0xFFFF007F),
            ],
          ).createShader(bounds),
          child: const Text(
            'VIDEO VAULT\nSTUDIO',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.2,
              height: 1.15,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomActions() {
    return GestureDetector(
      onTap: _navigateToApp,
      child: Container(
        width: double.infinity,
        height: 60,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color(0xFF00C6FF),
              Color(0xFF0072FF),
              Color(0xFF7928CA),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00C6FF).withValues(alpha: 0.4),
              blurRadius: 22,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text(
                'ENTER STUDIO',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.0,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: 12),
              Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom painter rendering ambient neon nebulas, drifting cyber stars, constellation lines, and touch ripples
class _LiveWallpaperPainter extends CustomPainter {
  final List<_CyberParticle> particles;
  final List<_TouchRipple> ripples;
  final double time;

  _LiveWallpaperPainter({
    required this.particles,
    required this.ripples,
    required this.time,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Deep Space Radial Nebulas
    final bgPaint = Paint();

    // Top-left cyan nebula glow
    final nebula1 = Rect.fromCircle(
      center: Offset(
        w * 0.2 + sin(time * 0.4) * 30,
        h * 0.25 + cos(time * 0.5) * 20,
      ),
      radius: w * 0.65,
    );
    bgPaint.shader = RadialGradient(
      colors: [
        const Color(0xFF00F2FE).withValues(alpha: 0.12),
        const Color(0xFF0072FF).withValues(alpha: 0.05),
        Colors.transparent,
      ],
    ).createShader(nebula1);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // Bottom-right violet nebula glow
    final nebula2 = Rect.fromCircle(
      center: Offset(
        w * 0.85 + cos(time * 0.3) * 25,
        h * 0.75 + sin(time * 0.4) * 25,
      ),
      radius: w * 0.7,
    );
    bgPaint.shader = RadialGradient(
      colors: [
        const Color(0xFF8A2BE2).withValues(alpha: 0.14),
        const Color(0xFFFF007F).withValues(alpha: 0.05),
        Colors.transparent,
      ],
    ).createShader(nebula2);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // 2. Draw Touch Ripples
    for (var r in ripples) {
      final age = time - r.createdAt;
      if (age < 1.2 && age >= 0) {
        final rippleRadius = age * 160.0;
        final rippleAlpha = (1.0 - (age / 1.2)).clamp(0.0, 1.0) * 0.5;
        final ripplePaint = Paint()
          ..color = AppTheme.accentCyan.withValues(alpha: rippleAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;
        canvas.drawCircle(r.position, rippleRadius, ripplePaint);
      }
    }

    // 3. Update & Draw Particles
    final particlePaint = Paint()..style = PaintingStyle.fill;
    final linePaint = Paint()..strokeWidth = 0.8;

    for (int i = 0; i < particles.length; i++) {
      final p = particles[i];

      // Update position
      p.x += p.vx;
      p.y += p.vy;

      // Screen edge wrapping
      if (p.x < 0) p.x = 1.0;
      if (p.x > 1.0) p.x = 0.0;
      if (p.y < 0) p.y = 1.0;
      if (p.y > 1.0) p.y = 0.0;

      final px = p.x * w;
      final py = p.y * h;

      // Draw constellation connections to nearby particles
      for (int j = i + 1; j < particles.length; j++) {
        final other = particles[j];
        final ox = other.x * w;
        final oy = other.y * h;
        final dx = px - ox;
        final dy = py - oy;
        final dist = sqrt(dx * dx + dy * dy);

        if (dist < 75.0) {
          final lineAlpha = (1.0 - (dist / 75.0)) * 0.22;
          linePaint.color = AppTheme.accentCyan.withValues(alpha: lineAlpha);
          canvas.drawLine(Offset(px, py), Offset(ox, oy), linePaint);
        }
      }

      // Draw star / node
      particlePaint.color = p.color.withValues(alpha: p.alpha);
      canvas.drawCircle(Offset(px, py), p.radius, particlePaint);

      // Faint glow halo on larger stars
      if (p.radius > 2.2) {
        particlePaint.color = p.color.withValues(alpha: p.alpha * 0.35);
        canvas.drawCircle(Offset(px, py), p.radius * 2.2, particlePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LiveWallpaperPainter oldDelegate) => true;
}

/// Painter for drawing segmented cyber arc rings
class _CyberRingPainter extends CustomPainter {
  final Color color;
  final int dashCount;
  final double radius;
  final double strokeWidth;

  _CyberRingPainter({
    required this.color,
    required this.dashCount,
    required this.radius,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final arcSpan = (2 * pi / dashCount) * 0.65;
    final gapSpan = (2 * pi / dashCount) * 0.35;

    for (int i = 0; i < dashCount; i++) {
      final startAngle = i * (arcSpan + gapSpan);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        arcSpan,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CyberRingPainter oldDelegate) => false;
}

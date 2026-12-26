import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:material_ui/material_ui.dart';

class _Spark {
  _Spark({
    required this.pos,
    required this.vel,
    required this.color,
    required this.size,
    required this.life,
    required this.maxLife,
    this.gravity = 240,
  });

  Vector2 pos;
  Vector2 vel;
  final Color color;
  final double size;
  double life;
  final double maxLife;
  final double gravity;
}

/// Burst of directional sparks or dust puffs at a world position.
class SparkBurstComponent extends Component {
  SparkBurstComponent({
    required Vector2 origin,
    required Color primaryColor,
    required Color secondaryColor,
    required int count,
    double speedMin = 90,
    double speedMax = 280,
    double directionBiasX = 0,
    double gravity = 320,
    double lifeMin = 0.16,
    double lifeMax = 0.34,
    double sizeMin = 2.5,
    double sizeMax = 5.5,
  }) {
    final rng = math.Random();
    for (var i = 0; i < count; i++) {
      final angle = rng.nextDouble() * math.pi * 2;
      final speed = speedMin + rng.nextDouble() * (speedMax - speedMin);
      final vx = math.cos(angle) * speed + directionBiasX;
      final vy = math.sin(angle) * speed - 60;
      final maxLife = lifeMin + rng.nextDouble() * (lifeMax - lifeMin);
      _sparks.add(
        _Spark(
          pos: origin.clone(),
          vel: Vector2(vx, vy),
          color: i.isEven ? primaryColor : secondaryColor,
          size: sizeMin + rng.nextDouble() * (sizeMax - sizeMin),
          life: maxLife,
          maxLife: maxLife,
          gravity: gravity,
        ),
      );
    }
  }

  final List<_Spark> _sparks = [];

  @override
  int get priority => 30;

  @override
  void update(double dt) {
    super.update(dt);
    for (final s in _sparks) {
      s.life -= dt;
      s.vel.y += s.gravity * dt;
      s.pos.x += s.vel.x * dt;
      s.pos.y += s.vel.y * dt;
    }
    _sparks.removeWhere((s) => s.life <= 0);
    if (_sparks.isEmpty) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    for (final s in _sparks) {
      final alpha = (s.life / s.maxLife).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = s.color.withValues(alpha: alpha)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s.size * alpha.clamp(0.35, 1.0);
      final tail = Offset(s.pos.x - s.vel.x * 0.025, s.pos.y - s.vel.y * 0.025);
      canvas.drawLine(tail, Offset(s.pos.x, s.pos.y), paint);
    }
  }
}

/// Expanding ring flash for parries and guard breaks.
class ShockwaveComponent extends PositionComponent {
  ShockwaveComponent({
    required Vector2 position,
    required this.color,
    this.maxRadius = 56,
    this.duration = 0.24,
  }) : super(position: position, priority: 28);

  final Color color;
  final double maxRadius;
  final double duration;
  double _elapsed = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final t = (_elapsed / duration).clamp(0.0, 1.0);
    final radius = 8 + (maxRadius - 8) * Curves.easeOut.transform(t);
    final alpha = (1.0 - t).clamp(0.0, 1.0);
    final paint = Paint()
      ..color = color.withValues(alpha: alpha * 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (5.0 * (1.0 - t)).clamp(1.0, 5.0);
    canvas.drawCircle(Offset.zero, radius, paint);
  }
}

/// Floating combat callout ("PARRY!", "GUARD BREAK!", "COUNTER!").
class FloatingCalloutComponent extends PositionComponent {
  FloatingCalloutComponent({
    required Vector2 position,
    required this.text,
    required this.color,
    this.duration = 0.85,
  }) : super(position: position, priority: 40);

  final String text;
  final Color color;
  final double duration;
  double _elapsed = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    position.y -= 36 * dt;
    if (_elapsed >= duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final t = (_elapsed / duration).clamp(0.0, 1.0);
    final alpha = t < 0.7 ? 1.0 : (1.0 - (t - 0.7) / 0.3).clamp(0.0, 1.0);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.4,
          color: color.withValues(alpha: alpha),
          shadows: [
            Shadow(
              color: Colors.black.withValues(alpha: alpha * 0.85),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
  }
}

class _Petal {
  _Petal({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.phase,
    required this.size,
  });

  double x;
  double y;
  final double vx;
  final double vy;
  double phase;
  final double size;
}

/// Drifting sakura petals / glowing embers across the fortress arena.
class AmbientPetalsComponent extends Component {
  AmbientPetalsComponent({
    required this.arenaWidth,
    required this.arenaHeight,
    required this.stage,
  }) {
    final rng = math.Random(stage * 77);
    for (var i = 0; i < 18; i++) {
      _petals.add(
        _Petal(
          x: rng.nextDouble() * arenaWidth,
          y: rng.nextDouble() * arenaHeight,
          vx: -18 - rng.nextDouble() * 28,
          vy: 12 + rng.nextDouble() * 20,
          phase: rng.nextDouble() * math.pi * 2,
          size: 2.5 + rng.nextDouble() * 3.0,
        ),
      );
    }
  }

  final double arenaWidth;
  final double arenaHeight;
  final int stage;
  final List<_Petal> _petals = [];

  @override
  int get priority => -5;

  @override
  void update(double dt) {
    super.update(dt);
    for (final p in _petals) {
      p.phase += dt * 2.2;
      p.x += (p.vx + math.sin(p.phase) * 10) * dt;
      p.y += p.vy * dt;
      if (p.x < -10) p.x = arenaWidth + 10;
      if (p.y > arenaHeight + 10) p.y = -10;
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final isBossStage = stage >= 3;
    final color = isBossStage
        ? const Color(0xFFFF9F1C).withValues(alpha: 0.45)
        : const Color(0xFFFFCCD5).withValues(alpha: 0.40);
    final paint = Paint()..color = color;
    for (final p in _petals) {
      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(math.sin(p.phase) * 0.8);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: p.size * 1.8,
          height: p.size,
        ),
        paint,
      );
      canvas.restore();
    }
  }
}

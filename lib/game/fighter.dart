import 'package:flame/components.dart';
import 'package:material_ui/material_ui.dart';

enum FighterStance { running, fighting }

enum FighterAction { idle, moving, punch, kick, hitstun, downed }

class FighterComponent extends PositionComponent {
  FighterComponent({
    required this.isPlayer,
    required this.giColor,
    required this.beltColor,
    required Vector2 position,
    this.maxHealth = 100,
  }) : health = maxHealth,
       super(
         position: position,
         size: Vector2(56, 112),
         anchor: Anchor.bottomCenter,
       );

  final bool isPlayer;
  final Color giColor;
  final Color beltColor;
  final double maxHealth;

  double health;
  bool facingRight = true;
  FighterStance stance = FighterStance.fighting;
  FighterAction action = FighterAction.idle;

  double actionTimer = 0;
  bool hasLandedHitThisSwing = false;
  double moveDirection = 0; // -1, 0, 1

  bool get isAlive => health > 0;
  bool get isBusy =>
      action == FighterAction.punch ||
      action == FighterAction.kick ||
      action == FighterAction.hitstun ||
      action == FighterAction.downed;

  void toggleStance() {
    if (isBusy || !isAlive) return;
    stance = stance == FighterStance.running
        ? FighterStance.fighting
        : FighterStance.running;
  }

  void startPunch() {
    if (isBusy || !isAlive) return;
    stance = FighterStance.fighting;
    action = FighterAction.punch;
    actionTimer = 0.24;
    hasLandedHitThisSwing = false;
  }

  void startKick() {
    if (isBusy || !isAlive) return;
    stance = FighterStance.fighting;
    action = FighterAction.kick;
    actionTimer = 0.34;
    hasLandedHitThisSwing = false;
  }

  void takeHit(double damage, {required double knockbackDir}) {
    if (!isAlive) return;
    final effectiveDamage = stance == FighterStance.running
        ? damage * 2.5
        : damage;
    health = (health - effectiveDamage).clamp(0, maxHealth);
    position.x += knockbackDir * 18;

    if (health <= 0) {
      action = FighterAction.downed;
      actionTimer = 0;
    } else {
      stance = FighterStance.fighting;
      action = FighterAction.hitstun;
      actionTimer = 0.28;
    }
  }

  double get attackReach => action == FighterAction.kick ? 78 : 60;
  double get attackDamage => action == FighterAction.kick ? 18 : 12;

  bool get isInActiveHitWindow {
    if (action == FighterAction.punch) {
      return actionTimer <= 0.16 && actionTimer >= 0.06;
    }
    if (action == FighterAction.kick) {
      return actionTimer <= 0.22 && actionTimer >= 0.08;
    }
    return false;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!isAlive) return;

    if (actionTimer > 0) {
      actionTimer -= dt;
      if (actionTimer <= 0) {
        actionTimer = 0;
        action = FighterAction.idle;
      }
      return;
    }

    if (moveDirection != 0) {
      final speed = stance == FighterStance.running ? 230.0 : 120.0;
      position.x += moveDirection * speed * dt;
      action = FighterAction.moving;
    } else {
      action = FighterAction.idle;
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    canvas.save();
    if (!facingRight) {
      canvas.translate(size.x, 0);
      canvas.scale(-1, 1);
    }

    final skinPaint = Paint()..color = const Color(0xFFE7C29F);
    final giPaint = Paint()..color = giColor;
    final beltPaint = Paint()..color = beltColor;
    final hairPaint = Paint()..color = const Color(0xFF1A1625);
    final outlinePaint = Paint()
      ..color = const Color(0xFF120F1A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    if (action == FighterAction.downed) {
      // Fallen silhouette
      final fallenRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(-12, size.y - 22, 86, 18),
        const Radius.circular(6),
      );
      canvas.drawRRect(fallenRect, giPaint);
      canvas.drawRRect(fallenRect, outlinePaint);
      canvas.drawCircle(Offset(-18, size.y - 13), 10, skinPaint);
      canvas.restore();
      return;
    }

    final lean = stance == FighterStance.running
        ? 8.0
        : (action == FighterAction.hitstun ? -8.0 : 0.0);

    // Shadow
    canvas.drawOval(
      Rect.fromLTWH(4, size.y - 8, size.x - 8, 10),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    // Legs
    final backLeg = RRect.fromRectAndRadius(
      Rect.fromLTWH(10, size.y - 44, 13, 42),
      const Radius.circular(4),
    );
    canvas.drawRRect(backLeg, giPaint);
    canvas.drawRRect(backLeg, outlinePaint);

    if (action == FighterAction.kick) {
      // Extended high kick
      final kickLeg = RRect.fromRectAndRadius(
        Rect.fromLTWH(28, size.y - 62, 46, 14),
        const Radius.circular(5),
      );
      canvas.drawRRect(kickLeg, giPaint);
      canvas.drawRRect(kickLeg, outlinePaint);
      canvas.drawCircle(Offset(76, size.y - 55), 6, skinPaint);
    } else {
      final frontLegX = stance == FighterStance.running ? 34.0 : 30.0;
      final frontLeg = RRect.fromRectAndRadius(
        Rect.fromLTWH(frontLegX, size.y - 44, 13, 42),
        const Radius.circular(4),
      );
      canvas.drawRRect(frontLeg, giPaint);
      canvas.drawRRect(frontLeg, outlinePaint);
    }

    // Torso
    final torso = RRect.fromRectAndRadius(
      Rect.fromLTWH(12 + lean * 0.4, size.y - 84, 30, 44),
      const Radius.circular(6),
    );
    canvas.drawRRect(torso, giPaint);
    canvas.drawRRect(torso, outlinePaint);

    // Belt
    canvas.drawRect(
      Rect.fromLTWH(12 + lean * 0.4, size.y - 50, 30, 7),
      beltPaint,
    );

    // Head + Headband
    final headCenter = Offset(28 + lean * 0.7, size.y - 96);
    canvas.drawCircle(headCenter, 12, skinPaint);
    canvas.drawArc(
      Rect.fromCircle(center: headCenter, radius: 12),
      3.14,
      3.14,
      true,
      hairPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(headCenter.dx - 12, headCenter.dy - 5, 24, 4),
      beltPaint,
    );

    // Arm / Punch
    if (action == FighterAction.punch) {
      final punchArm = RRect.fromRectAndRadius(
        Rect.fromLTWH(34, size.y - 78, 36, 11),
        const Radius.circular(4),
      );
      canvas.drawRRect(punchArm, giPaint);
      canvas.drawRRect(punchArm, outlinePaint);
      canvas.drawCircle(Offset(72, size.y - 72.5), 5.5, skinPaint);
    } else if (stance == FighterStance.fighting) {
      final guardArm = RRect.fromRectAndRadius(
        Rect.fromLTWH(34, size.y - 76, 16, 11),
        const Radius.circular(4),
      );
      canvas.drawRRect(guardArm, giPaint);
      canvas.drawRRect(guardArm, outlinePaint);
      canvas.drawCircle(Offset(52, size.y - 70.5), 5, skinPaint);
    } else {
      final runArm = RRect.fromRectAndRadius(
        Rect.fromLTWH(26 + lean * 0.4, size.y - 72, 16, 10),
        const Radius.circular(4),
      );
      canvas.drawRRect(runArm, giPaint);
      canvas.drawRRect(runArm, outlinePaint);
    }

    canvas.restore();
  }
}

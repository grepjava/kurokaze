import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:material_ui/material_ui.dart';

enum FighterStance { running, fighting }

enum StrikeHeight { high, mid, low }

enum FighterAction {
  idle,
  moving,
  punch,
  kick,
  sweep,
  flyingKick,
  guard,
  parrySuccess,
  bow,
  hitstun,
  guardBreak,
  downed,
}

enum HitOutcome { hit, counterHit, blocked, parried, guardBroken }

class FighterComponent extends PositionComponent {
  FighterComponent({
    required this.isPlayer,
    required this.giColor,
    required this.beltColor,
    required Vector2 position,
    this.maxHealth = 100,
    this.maxPosture = 100,
    this.reachBonus = 0,
    this.kickReachBonus = 0,
    this.speedMultiplier = 1.0,
    this.damageMultiplier = 1.0,
    this.punchDamageMultiplier = 1.0,
    this.kickDamageMultiplier = 1.0,
    this.sweepDamageMultiplier = 1.0,
    this.postureDamageMultiplier = 1.0,
    this.sweepPostureRestore = 0,
    this.parryWindow = parryWindowSeconds,
    this.hasSpear = false,
    this.isArmored = false,
  }) : health = maxHealth,
       posture = maxPosture,
       super(
         position: position,
         size: Vector2(56, 112),
         anchor: Anchor.bottomCenter,
       );

  final bool isPlayer;
  final Color giColor;
  final Color beltColor;
  final double maxHealth;
  final double maxPosture;
  final double reachBonus;
  final double kickReachBonus;
  final double speedMultiplier;
  final double punchDamageMultiplier;
  final double kickDamageMultiplier;
  final double sweepDamageMultiplier;
  final double postureDamageMultiplier;
  final double sweepPostureRestore;
  final double parryWindow;
  final bool hasSpear;
  final bool isArmored;

  double health;
  double posture;
  bool facingRight = true;
  FighterStance stance = FighterStance.fighting;
  FighterAction action = FighterAction.idle;

  double actionTimer = 0;
  double actionDuration = 0;
  bool hasLandedHitThisSwing = false;
  double moveDirection = 0; // -1, 0, 1
  bool guardHeld = false;
  double _guardElapsed = 0;
  double _animTime = 0;
  double _hitFlashTimer = 0;
  double damageMultiplier;
  bool isRegenerating = false;

  static const double parryWindowSeconds = 0.20;

  bool get isAlive => health > 0;
  bool get isAttacking =>
      action == FighterAction.punch ||
      action == FighterAction.kick ||
      action == FighterAction.sweep ||
      action == FighterAction.flyingKick;

  bool get isBusy =>
      isAttacking ||
      action == FighterAction.parrySuccess ||
      action == FighterAction.bow ||
      action == FighterAction.hitstun ||
      action == FighterAction.guardBreak ||
      action == FighterAction.downed;

  bool get isParryWindowActive =>
      action == FighterAction.guard && _guardElapsed <= parryWindow;

  double get actionProgress => actionDuration > 0
      ? (1.0 - (actionTimer / actionDuration)).clamp(0.0, 1.0)
      : 0.0;

  void toggleStance() {
    if (isBusy || !isAlive) return;
    guardHeld = false;
    stance = stance == FighterStance.running
        ? FighterStance.fighting
        : FighterStance.running;
  }

  void setGuard(bool held) {
    if (!isAlive) {
      guardHeld = false;
      return;
    }
    if (held && !guardHeld) {
      _guardElapsed = 0;
    }
    guardHeld = held;
    if (held && !isBusy) {
      stance = FighterStance.fighting;
      action = FighterAction.guard;
    } else if (!held && action == FighterAction.guard) {
      action = FighterAction.idle;
    }
  }

  void startBow() {
    if (isBusy || !isAlive) return;
    guardHeld = false;
    stance = FighterStance.fighting;
    action = FighterAction.bow;
    actionDuration = 0.65;
    actionTimer = actionDuration;
  }

  void startPunch() {
    if (isBusy || !isAlive) return;
    guardHeld = false;
    if (stance == FighterStance.running && moveDirection != 0) {
      startFlyingKick();
      return;
    }
    stance = FighterStance.fighting;
    action = FighterAction.punch;
    actionDuration = 0.26;
    actionTimer = actionDuration;
    hasLandedHitThisSwing = false;
  }

  void startKick() {
    if (isBusy || !isAlive) return;
    guardHeld = false;
    if (stance == FighterStance.running && moveDirection != 0) {
      startFlyingKick();
      return;
    }
    stance = FighterStance.fighting;
    action = FighterAction.kick;
    actionDuration = 0.36;
    actionTimer = actionDuration;
    hasLandedHitThisSwing = false;
  }

  void startSweep() {
    if (isBusy || !isAlive) return;
    guardHeld = false;
    stance = FighterStance.fighting;
    action = FighterAction.sweep;
    actionDuration = 0.38;
    actionTimer = actionDuration;
    hasLandedHitThisSwing = false;
  }

  void startFlyingKick() {
    if (isBusy || !isAlive) return;
    guardHeld = false;
    stance = FighterStance.fighting;
    action = FighterAction.flyingKick;
    actionDuration = 0.42;
    actionTimer = actionDuration;
    hasLandedHitThisSwing = false;
  }

    void onParryLanded() {
    action = FighterAction.parrySuccess;
    actionDuration = 0.16;
    actionTimer = actionDuration;
    posture = (posture + 25).clamp(0, maxPosture);
    if (isPlayer && isAlive) {
      health = (health + 6).clamp(0, maxHealth);
    }
  }

  void onAttackParried({required double knockbackDir}) {
    position.x += knockbackDir * 14;
    posture = (posture - 38).clamp(0, maxPosture);
    _hitFlashTimer = 0.14;
    if (posture <= 0) {
      action = FighterAction.guardBreak;
      actionDuration = 0.95;
      actionTimer = actionDuration;
    } else {
      action = FighterAction.hitstun;
      actionDuration = 0.42;
      actionTimer = actionDuration;
    }
  }

  HitOutcome takeHit(
    double damage, {
    required StrikeHeight height,
    required double knockbackDir,
    double postureDamageMultiplier = 1.0,
  }) {
    if (!isAlive) return HitOutcome.hit;

    // Standing guard can parry any attack in the tight parry window,
    // and blocks high/mid strikes; low sweeps bypass standing guard!
    if (action == FighterAction.guard) {
      if (isParryWindowActive) {
        onParryLanded();
        return HitOutcome.parried;
      }
      if (height != StrikeHeight.low) {
        final chip = damage * 0.15;
        health = (health - chip).clamp(0, maxHealth);
        posture = (posture - damage * 1.45 * postureDamageMultiplier).clamp(
          0,
          maxPosture,
        );
        position.x += knockbackDir * 8;
        if (health <= 0) {
          action = FighterAction.downed;
          actionTimer = 0;
          return HitOutcome.hit;
        }
        if (posture <= 0) {
          guardHeld = false;
          action = FighterAction.guardBreak;
          actionDuration = 0.95;
          actionTimer = actionDuration;
          _hitFlashTimer = 0.18;
          return HitOutcome.guardBroken;
        }
        return HitOutcome.blocked;
      }
    }

    final isCounter =
        action == FighterAction.guardBreak ||
        stance == FighterStance.running ||
        isInWindup;
    final multiplier = stance == FighterStance.running
        ? 2.2
        : (action == FighterAction.guardBreak ? 1.65 : (isInWindup ? 1.3 : 1.0));
    final effectiveDamage = damage * multiplier;
    health = (health - effectiveDamage).clamp(0, maxHealth);
    posture = (posture - damage * 0.5).clamp(0, maxPosture);
    position.x += knockbackDir * (isCounter ? 24 : 18);
    _hitFlashTimer = 0.14;

    if (health <= 0) {
      action = FighterAction.downed;
      actionTimer = 0;
    } else {
      guardHeld = false;
      stance = FighterStance.fighting;
      action = FighterAction.hitstun;
      actionDuration = isCounter ? 0.34 : 0.26;
      actionTimer = actionDuration;
    }
    return isCounter ? HitOutcome.counterHit : HitOutcome.hit;
  }

  double get attackReach =>
      (switch (action) {
        FighterAction.kick => 80.0 + kickReachBonus,
        FighterAction.sweep => 72.0,
        FighterAction.flyingKick => 86.0 + kickReachBonus,
        _ => 62.0,
      }) +
      reachBonus;

  double get attackDamage =>
      (switch (action) {
        FighterAction.kick => 18.0 * kickDamageMultiplier,
        FighterAction.sweep => 13.0 * sweepDamageMultiplier,
        FighterAction.flyingKick => 22.0 * kickDamageMultiplier,
        _ => 12.0 * punchDamageMultiplier,
      }) *
      damageMultiplier;

  StrikeHeight get attackHeight => switch (action) {
    FighterAction.kick || FighterAction.flyingKick => StrikeHeight.high,
    FighterAction.sweep => StrikeHeight.low,
    _ => StrikeHeight.mid,
  };

  bool get isInWindup {
    if (!isAttacking) return false;
    return actionProgress < 0.36;
  }

  bool get isInActiveHitWindow {
    if (!isAttacking) return false;
    final p = actionProgress;
    return p >= 0.36 && p <= 0.72;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _animTime += dt;
    if (_hitFlashTimer > 0) {
      _hitFlashTimer = math.max(0, _hitFlashTimer - dt);
    }
    if (!isAlive) return;

    if (action == FighterAction.guard) {
      _guardElapsed += dt;
    } else if (action != FighterAction.guardBreak &&
        action != FighterAction.hitstun) {
      // Steadily recover posture when not holding guard or staggered
      posture = (posture + 14 * dt).clamp(0, maxPosture);
    }

    if (action == FighterAction.flyingKick) {
      final dir = facingRight ? 1.0 : -1.0;
      position.x += dir * 240 * dt;
    }

    if (actionTimer > 0) {
      actionTimer -= dt;
      if (actionTimer <= 0) {
        actionTimer = 0;
        actionDuration = 0;
        if (action == FighterAction.guardBreak) {
          posture = maxPosture * 0.45;
        }
        action = guardHeld ? FighterAction.guard : FighterAction.idle;
      }
      return;
    }

    if (guardHeld) {
      stance = FighterStance.fighting;
      action = FighterAction.guard;
      return;
    }

    if (moveDirection != 0) {
      final speed =
          (stance == FighterStance.running ? 245.0 : 128.0) * speedMultiplier;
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

    final hitFlash = _hitFlashTimer > 0;
    final skinPaint = Paint()
      ..color = hitFlash ? const Color(0xFFFFFFFF) : const Color(0xFFE7C29F);
    final giPaint = Paint()
      ..color = hitFlash ? const Color(0xFFFFD6D6) : giColor;
    final beltPaint = Paint()..color = beltColor;
    final hairPaint = Paint()..color = const Color(0xFF1A1625);
    final outlinePaint = Paint()
      ..color = const Color(0xFF120F1A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    if (action == FighterAction.downed) {
      canvas.drawOval(
        Rect.fromLTWH(-18, size.y - 10, 96, 12),
        Paint()..color = Colors.black.withValues(alpha: 0.35),
      );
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

    final breathe = math.sin(_animTime * 4.2) * 1.4;
    final stride = action == FighterAction.moving
        ? math.sin(_animTime * (stance == FighterStance.running ? 16 : 9))
        : 0.0;
    final isJumping = action == FighterAction.flyingKick;
    final jumpLift = isJumping
        ? math.sin(actionProgress * math.pi) * 26.0
        : 0.0;

    final lean = switch (action) {
      FighterAction.bow => 14.0,
      FighterAction.hitstun => -10.0,
      FighterAction.guardBreak => -14.0 + math.sin(_animTime * 24) * 3.0,
      FighterAction.sweep => -8.0,
      FighterAction.flyingKick => 12.0,
      _ when stance == FighterStance.running => 9.0,
      _ when isInWindup => -6.0,
      _ => 0.0,
    };

    // Ground shadow (stays on floor even during flying kick)
    final shadowScale = (1.0 - jumpLift / 90.0).clamp(0.55, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x / 2, size.y - 3),
        width: (size.x - 6) * shadowScale,
        height: 10 * shadowScale,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.38),
    );

    canvas.translate(0, -jumpLift);

    // Subtle green Ki-regen aura when stepping back to recover HP
    if (isRegenerating) {
      final pulse = 0.18 + 0.14 * math.sin(_animTime * 7.0).abs();
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.x / 2, size.y - 54),
          width: 58,
          height: 102,
        ),
        Paint()..color = const Color(0xFF52B788).withValues(alpha: pulse),
      );
    }

    // Subtle parry halo when in active parry timing window
    if (isParryWindowActive || action == FighterAction.parrySuccess) {
      canvas.drawCircle(
        Offset(40, size.y - 68),
        action == FighterAction.parrySuccess ? 26 : 18,
        Paint()
          ..color = const Color(0xFFF4D35E).withValues(
            alpha: action == FighterAction.parrySuccess ? 0.45 : 0.25,
          ),
      );
    }

    // Wind-up glint telegraph so players can read & parry strikes
    if (isInWindup) {
      final glintPos = switch (action) {
        FighterAction.sweep => Offset(32, size.y - 18),
        FighterAction.kick || FighterAction.flyingKick => Offset(36, size.y - 54),
        _ => Offset(26, size.y - 72),
      };
      final glintColor = action == FighterAction.sweep
          ? const Color(0xFFFF9F1C)
          : const Color(0xFFF4D35E);
      canvas.drawCircle(
        glintPos,
        8 * (1.0 - actionProgress / 0.36).clamp(0.2, 1.0),
        Paint()..color = glintColor.withValues(alpha: 0.75),
      );
    }

    // Back leg
    final backLegShift = stride * (stance == FighterStance.running ? 9 : 4);
    final backLeg = RRect.fromRectAndRadius(
      Rect.fromLTWH(10 - backLegShift, size.y - 44, 13, 42),
      const Radius.circular(4),
    );
    canvas.drawRRect(backLeg, giPaint);
    canvas.drawRRect(backLeg, outlinePaint);

    // Front leg / kicks
    if ((action == FighterAction.kick || action == FighterAction.flyingKick) &&
        !isInWindup) {
      final ext = action == FighterAction.flyingKick ? 52.0 : 46.0;
      final kickLeg = RRect.fromRectAndRadius(
        Rect.fromLTWH(28, size.y - 62, ext, 14),
        const Radius.circular(5),
      );
      canvas.drawRRect(kickLeg, giPaint);
      canvas.drawRRect(kickLeg, outlinePaint);
      canvas.drawCircle(Offset(30 + ext, size.y - 55), 6, skinPaint);
      // Motion arc
      if (isInActiveHitWindow) {
        canvas.drawArc(
          Rect.fromLTWH(26, size.y - 84, ext + 16, 48),
          -0.9,
          1.4,
          false,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5,
        );
      }
    } else if (action == FighterAction.sweep && !isInWindup) {
      final sweepLeg = RRect.fromRectAndRadius(
        Rect.fromLTWH(22, size.y - 18, 48, 13),
        const Radius.circular(5),
      );
      canvas.drawRRect(sweepLeg, giPaint);
      canvas.drawRRect(sweepLeg, outlinePaint);
      canvas.drawCircle(Offset(72, size.y - 11.5), 5.5, skinPaint);
      if (isInActiveHitWindow) {
        canvas.drawLine(
          Offset(26, size.y - 6),
          Offset(78, size.y - 6),
          Paint()
            ..color = const Color(0xFFFF9F1C).withValues(alpha: 0.65)
            ..strokeWidth = 3,
        );
      }
    } else {
      final frontLegX =
          (stance == FighterStance.running ? 34.0 : 30.0) + backLegShift;
      final frontLeg = RRect.fromRectAndRadius(
        Rect.fromLTWH(frontLegX, size.y - 44, 13, 42),
        const Radius.circular(4),
      );
      canvas.drawRRect(frontLeg, giPaint);
      canvas.drawRRect(frontLeg, outlinePaint);
    }

    // Torso
    final torsoDrop = action == FighterAction.sweep
        ? 18.0
        : (action == FighterAction.bow ? 10.0 : breathe);
    final torso = RRect.fromRectAndRadius(
      Rect.fromLTWH(12 + lean * 0.4, size.y - 84 + torsoDrop, 30, 44),
      const Radius.circular(6),
    );
    canvas.drawRRect(torso, giPaint);
    canvas.drawRRect(torso, outlinePaint);

    // Belt
    canvas.drawRect(
      Rect.fromLTWH(12 + lean * 0.4, size.y - 50 + torsoDrop, 30, 7),
      beltPaint,
    );

    // Armored shoulder pauldrons & chest trim for Brute / Warlord
    if (isArmored) {
      final armorPaint = Paint()..color = beltColor.withValues(alpha: 0.85);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(8 + lean * 0.4, size.y - 86 + torsoDrop, 14, 10),
          const Radius.circular(3),
        ),
        armorPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(32 + lean * 0.4, size.y - 86 + torsoDrop, 14, 10),
          const Radius.circular(3),
        ),
        armorPaint,
      );
    }

    // Spear shaft & blade for Spearman archetype
    if (hasSpear) {
      final thrusting =
          (action == FighterAction.punch || action == FighterAction.kick) &&
          !isInWindup;
      final spearY = size.y - 70 + torsoDrop;
      final startX = thrusting ? 18.0 : 4.0;
      final endX = thrusting ? 96.0 : 66.0;
      canvas.drawLine(
        Offset(startX, spearY),
        Offset(endX, spearY),
        Paint()
          ..color = const Color(0xFF8D6E63)
          ..strokeWidth = 3.5,
      );
      final tip = Path()
        ..moveTo(endX, spearY - 4)
        ..lineTo(endX + 12, spearY)
        ..lineTo(endX, spearY + 4)
        ..close();
      canvas.drawPath(tip, Paint()..color = const Color(0xFFE0E6ED));
    }

    // Head + Flowing Headband
    final headCenter = Offset(28 + lean * 0.85, size.y - 96 + torsoDrop);
    // Flowing headband tails behind head
    final tailWave = math.sin(_animTime * 9.0) * 4.5;
    final tailPath = Path()
      ..moveTo(headCenter.dx - 11, headCenter.dy - 3)
      ..quadraticBezierTo(
        headCenter.dx - 22,
        headCenter.dy - 2 + tailWave,
        headCenter.dx - 30,
        headCenter.dy + 4 + tailWave * 1.2,
      );
    canvas.drawPath(
      tailPath,
      Paint()
        ..color = beltColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(headCenter, 12, skinPaint);
    canvas.drawArc(
      Rect.fromCircle(center: headCenter, radius: 12),
      math.pi,
      math.pi,
      true,
      hairPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(headCenter.dx - 12, headCenter.dy - 5, 24, 4),
      beltPaint,
    );

    // Arms
    if (action == FighterAction.punch && !isInWindup) {
      final punchArm = RRect.fromRectAndRadius(
        Rect.fromLTWH(34, size.y - 78 + torsoDrop, 38, 11),
        const Radius.circular(4),
      );
      canvas.drawRRect(punchArm, giPaint);
      canvas.drawRRect(punchArm, outlinePaint);
      canvas.drawCircle(Offset(74, size.y - 72.5 + torsoDrop), 5.5, skinPaint);
      if (isInActiveHitWindow) {
        canvas.drawLine(
          Offset(48, size.y - 72.5 + torsoDrop),
          Offset(80, size.y - 72.5 + torsoDrop),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.65)
            ..strokeWidth = 3,
        );
      }
    } else if (action == FighterAction.guard ||
        action == FighterAction.parrySuccess) {
      // Raised forearm guard
      final guardArm = RRect.fromRectAndRadius(
        Rect.fromLTWH(35, size.y - 86 + torsoDrop, 11, 26),
        const Radius.circular(4),
      );
      canvas.drawRRect(guardArm, giPaint);
      canvas.drawRRect(guardArm, outlinePaint);
      canvas.drawCircle(Offset(40.5, size.y - 88 + torsoDrop), 5, skinPaint);
    } else if (action == FighterAction.bow) {
      final bowArm = RRect.fromRectAndRadius(
        Rect.fromLTWH(24 + lean * 0.4, size.y - 68 + torsoDrop, 12, 22),
        const Radius.circular(4),
      );
      canvas.drawRRect(bowArm, giPaint);
      canvas.drawRRect(bowArm, outlinePaint);
    } else if (stance == FighterStance.fighting) {
      final guardArm = RRect.fromRectAndRadius(
        Rect.fromLTWH(34 + (isInWindup ? -10 : 0), size.y - 76 + torsoDrop, 16, 11),
        const Radius.circular(4),
      );
      canvas.drawRRect(guardArm, giPaint);
      canvas.drawRRect(guardArm, outlinePaint);
      canvas.drawCircle(
        Offset(52 + (isInWindup ? -10 : 0), size.y - 70.5 + torsoDrop),
        5,
        skinPaint,
      );
    } else {
      final runArm = RRect.fromRectAndRadius(
        Rect.fromLTWH(26 + lean * 0.4 - backLegShift * 0.5, size.y - 72 + torsoDrop, 16, 10),
        const Radius.circular(4),
      );
      canvas.drawRRect(runArm, giPaint);
      canvas.drawRRect(runArm, outlinePaint);
    }

    // Staggered stars indicator on guard break
    if (action == FighterAction.guardBreak) {
      for (var i = 0; i < 3; i++) {
        final a = _animTime * 6 + i * (math.pi * 2 / 3);
        canvas.drawCircle(
          Offset(
            headCenter.dx + math.cos(a) * 16,
            headCenter.dy - 18 + math.sin(a) * 4,
          ),
          2.6,
          Paint()..color = const Color(0xFFF4D35E),
        );
      }
    }

    canvas.restore();
  }
}

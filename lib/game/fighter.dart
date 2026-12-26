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
    this.hasConicalHat = false,
    this.hasShinobiMask = false,
    this.hasWarlordHelm = false,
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
  final bool hasConicalHat;
  final bool hasShinobiMask;
  final bool hasWarlordHelm;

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

  static const double parryWindowSeconds = 0.28;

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
    actionDuration = isPlayer ? 0.26 : 0.46;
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
    actionDuration = isPlayer ? 0.36 : 0.56;
    actionTimer = actionDuration;
    hasLandedHitThisSwing = false;
  }

  void startSweep() {
    if (isBusy || !isAlive) return;
    guardHeld = false;
    stance = FighterStance.fighting;
    action = FighterAction.sweep;
    actionDuration = isPlayer ? 0.38 : 0.58;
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
      health = (health + 8).clamp(0, maxHealth);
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
        : (action == FighterAction.guardBreak
              ? 1.65
              : (isInWindup ? 1.3 : 1.0));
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
        FighterAction.kick => (isPlayer ? 92.0 : 78.0) + kickReachBonus,
        FighterAction.sweep => isPlayer ? 84.0 : 72.0,
        FighterAction.flyingKick => (isPlayer ? 98.0 : 84.0) + kickReachBonus,
        _ => isPlayer ? 78.0 : 66.0,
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
    return actionProgress < (isPlayer ? 0.36 : 0.46);
  }

  bool get isInActiveHitWindow {
    if (!isAttacking) return false;
    final p = actionProgress;
    final start = isPlayer ? 0.36 : 0.46;
    return p >= start && p <= 0.76;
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

  Color _shade(Color c, double factor) {
    return Color.fromARGB(
      (c.a * 255).round().clamp(0, 255),
      ((c.r * 255) * factor).round().clamp(0, 255),
      ((c.g * 255) * factor).round().clamp(0, 255),
      ((c.b * 255) * factor).round().clamp(0, 255),
    );
  }

  /// Draws a tapered, anatomically contoured limb segment from [a] to [b].
  void _drawLimb(
    Canvas canvas,
    Offset a,
    Offset b,
    double widthA,
    double widthB,
    Color fillColor,
    Color outlineColor,
  ) {
    final diff = b - a;
    final len = diff.distance;
    if (len < 0.5) return;
    final nx = -diff.dy / len;
    final ny = diff.dx / len;

    final p1 = Offset(a.dx + nx * widthA * 0.5, a.dy + ny * widthA * 0.5);
    final p2 = Offset(b.dx + nx * widthB * 0.5, b.dy + ny * widthB * 0.5);
    final p3 = Offset(b.dx - nx * widthB * 0.5, b.dy - ny * widthB * 0.5);
    final p4 = Offset(a.dx - nx * widthA * 0.5, a.dy - ny * widthA * 0.5);

    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..close();

    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.drawCircle(a, widthA * 0.48, Paint()..color = fillColor);
    canvas.drawCircle(b, widthB * 0.48, Paint()..color = fillColor);
    canvas.drawPath(
      path,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// Draws a realistic bare foot / waraji sandal at [ankle].
  void _drawFoot(
    Canvas canvas,
    Offset ankle,
    Color skinColor,
    Color wrapColor, {
    double angle = 0,
  }) {
    canvas.save();
    canvas.translate(ankle.dx, ankle.dy);
    canvas.rotate(angle);
    // Ankle wrap
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4.5, -5, 9, 5),
        const Radius.circular(2),
      ),
      Paint()..color = wrapColor,
    );
    // Foot silhouette
    final foot = Path()
      ..moveTo(-5, -1)
      ..lineTo(10, 0)
      ..quadraticBezierTo(13, 3.5, 9, 5)
      ..lineTo(-5, 5)
      ..quadraticBezierTo(-7, 2.5, -5, -1)
      ..close();
    canvas.drawPath(foot, Paint()..color = skinColor);
    canvas.drawPath(
      foot,
      Paint()
        ..color = const Color(0xFF15101D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    canvas.restore();
  }

  /// Draws a wrapped martial-arts fist at [pos].
  void _drawFist(Canvas canvas, Offset pos, Color skinColor, Color wrapColor) {
    canvas.drawCircle(
      Offset(pos.dx - 2, pos.dy),
      4.4,
      Paint()..color = wrapColor,
    );
    canvas.drawCircle(pos, 4.8, Paint()..color = skinColor);
    canvas.drawCircle(
      pos,
      4.8,
      Paint()
        ..color = const Color(0xFF15101D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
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
    final skinBase = hitFlash
        ? const Color(0xFFFFFFFF)
        : const Color(0xFFE0B48C);
    final skinShadow = hitFlash
        ? const Color(0xFFFFFFFF)
        : const Color(0xFFB88862);
    final giBase = hitFlash ? const Color(0xFFFFD6D6) : giColor;
    final giDark = hitFlash ? const Color(0xFFFFB5B5) : _shade(giColor, 0.72);
    final giLight = hitFlash ? const Color(0xFFFFFFFF) : _shade(giColor, 1.12);
    final wrapColor = isPlayer
        ? const Color(0xFFE9E2D0)
        : _shade(beltColor, 0.75);
    const outlineColor = Color(0xFF120E1A);
    const hairColor = Color(0xFF17131F);

    // Downed / KO pose
    if (action == FighterAction.downed) {
      canvas.drawOval(
        Rect.fromLTWH(-24, size.y - 9, 108, 12),
        Paint()..color = Colors.black.withValues(alpha: 0.42),
      );
      _drawLimb(
        canvas,
        Offset(28, size.y - 12),
        Offset(68, size.y - 8),
        14,
        10,
        giDark,
        outlineColor,
      );
      _drawFoot(canvas, Offset(70, size.y - 8), skinShadow, wrapColor);
      _drawLimb(
        canvas,
        Offset(-6, size.y - 13),
        Offset(32, size.y - 12),
        20,
        18,
        giBase,
        outlineColor,
      );
      canvas.drawRect(
        Rect.fromLTWH(20, size.y - 21, 7, 17),
        Paint()..color = beltColor,
      );
      // Fallen head
      canvas.drawCircle(Offset(-14, size.y - 13), 9.5, Paint()..color = skinBase);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(-14, size.y - 13), radius: 9.5),
        math.pi * 0.7,
        math.pi * 1.2,
        true,
        Paint()..color = hairColor,
      );
      canvas.restore();
      return;
    }

    final breathe = math.sin(_animTime * 4.0) * 1.4;
    final isMoving = action == FighterAction.moving;
    final strideSpeed = stance == FighterStance.running ? 16.0 : 9.5;
    final stride = isMoving ? math.sin(_animTime * strideSpeed) : 0.0;
    final strideCos = isMoving ? math.cos(_animTime * strideSpeed) : 0.0;

    final isJumping = action == FighterAction.flyingKick;
    final jumpLift = isJumping
        ? math.sin(actionProgress * math.pi) * 28.0
        : 0.0;

    // Ground shadow stays anchored on the floor
    final shadowScale = (1.0 - jumpLift / 95.0).clamp(0.55, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x / 2, size.y - 2),
        width: 58 * shadowScale,
        height: 11 * shadowScale,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.42),
    );

    canvas.translate(0, -jumpLift);

    // Subtle green Ki-regen aura when stepping back to recover HP
    if (isRegenerating) {
      final pulse = 0.16 + 0.14 * math.sin(_animTime * 7.0).abs();
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.x / 2, size.y - 54),
          width: 60,
          height: 104,
        ),
        Paint()..color = const Color(0xFF52B788).withValues(alpha: pulse),
      );
    }

    // Subtle golden parry halo
    if (isParryWindowActive || action == FighterAction.parrySuccess) {
      final haloRadius = action == FighterAction.parrySuccess ? 28.0 : 20.0;
      canvas.drawCircle(
        Offset(40, size.y - 68),
        haloRadius,
        Paint()
          ..color = const Color(0xFFF4D35E).withValues(
            alpha: action == FighterAction.parrySuccess ? 0.45 : 0.24,
          ),
      );
    }

    // Wind-up glint telegraph
    if (isInWindup) {
      final glintPos = switch (action) {
        FighterAction.sweep => Offset(36, size.y - 18),
        FighterAction.kick || FighterAction.flyingKick => Offset(38, size.y - 56),
        _ => Offset(28, size.y - 74),
      };
      final glintColor = action == FighterAction.sweep
          ? const Color(0xFFFF9F1C)
          : const Color(0xFFF4D35E);
      final r = 9 * (1.0 - actionProgress / 0.36).clamp(0.25, 1.0);
      canvas.drawCircle(glintPos, r, Paint()..color = glintColor.withValues(alpha: 0.8));
      canvas.drawCircle(glintPos, r * 0.45, Paint()..color = Colors.white);
    }

    // Core skeleton anchor points
    final crouchDrop = switch (action) {
      FighterAction.sweep => 22.0,
      FighterAction.bow => 8.0,
      FighterAction.guard => 4.0,
      FighterAction.hitstun => 3.0,
      FighterAction.guardBreak => 6.0,
      _ when stance == FighterStance.running => 5.0,
      _ => 2.0 + breathe * 0.5,
    };

    final torsoLean = switch (action) {
      FighterAction.bow => 20.0,
      FighterAction.hitstun => -12.0,
      FighterAction.guardBreak => -14.0 + math.sin(_animTime * 24) * 3.0,
      FighterAction.sweep => -10.0,
      FighterAction.kick => -8.0,
      FighterAction.flyingKick => -6.0,
      FighterAction.punch when !isInWindup => 7.0,
      _ when stance == FighterStance.running => 12.0,
      _ when isInWindup => -7.0,
      _ => 2.0,
    };

    final hipCenter = Offset(27, size.y - 46 + crouchDrop);
    final shoulderCenter = Offset(
      hipCenter.dx + torsoLean * 0.65,
      hipCenter.dy - 36 + (action == FighterAction.bow ? 12 : 0),
    );
    final neckBase = Offset(
      shoulderCenter.dx + torsoLean * 0.15,
      shoulderCenter.dy - 5,
    );
    final headCenter = Offset(
      neckBase.dx + torsoLean * 0.25,
      neckBase.dy - 11,
    );

    // Warlord flowing dark cloak behind body
    if (hasWarlordHelm) {
      final wave = math.sin(_animTime * 7.5) * 6.0;
      final cape = Path()
        ..moveTo(shoulderCenter.dx - 8, shoulderCenter.dy - 2)
        ..quadraticBezierTo(
          shoulderCenter.dx - 26,
          hipCenter.dy + wave * 0.4,
          shoulderCenter.dx - 30 + wave,
          size.y - 12,
        )
        ..lineTo(hipCenter.dx - 8, size.y - 14)
        ..lineTo(shoulderCenter.dx + 2, shoulderCenter.dy + 4)
        ..close();
      canvas.drawPath(cape, Paint()..color = const Color(0xFF1A0913));
      canvas.drawPath(
        cape,
        Paint()
          ..color = beltColor.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // --- BACK ARM (drawn behind torso) ---
    final backShoulder = Offset(shoulderCenter.dx - 7, shoulderCenter.dy + 3);
    Offset backElbow;
    Offset backHand;
    if (action == FighterAction.sweep && !isInWindup) {
      backElbow = Offset(backShoulder.dx - 8, backShoulder.dy + 22);
      backHand = Offset(backShoulder.dx - 12, size.y - 6);
    } else if (action == FighterAction.guard ||
        action == FighterAction.parrySuccess) {
      backElbow = Offset(shoulderCenter.dx + 8, shoulderCenter.dy + 12);
      backHand = Offset(shoulderCenter.dx + 15, shoulderCenter.dy - 4);
    } else if (action == FighterAction.bow) {
      backElbow = Offset(backShoulder.dx + 4, backShoulder.dy + 16);
      backHand = Offset(hipCenter.dx + 6, hipCenter.dy + 2);
    } else if (stance == FighterStance.running) {
      backElbow = Offset(
        backShoulder.dx - 8 - stride * 9,
        backShoulder.dy + 14,
      );
      backHand = Offset(backElbow.dx + 10, backElbow.dy + 3 - stride * 4);
    } else {
      // Chambered martial arts rear fist
      backElbow = Offset(backShoulder.dx - 8, backShoulder.dy + 15);
      backHand = Offset(backShoulder.dx + 4, backShoulder.dy + 19);
    }
    _drawLimb(canvas, backShoulder, backElbow, 11, 9, giDark, outlineColor);
    _drawLimb(canvas, backElbow, backHand, 8.5, 6.5, skinShadow, outlineColor);
    _drawFist(canvas, backHand, skinShadow, wrapColor);

    // --- BACK LEG (drawn behind torso) ---
    final backHip = Offset(hipCenter.dx - 6, hipCenter.dy + 2);
    Offset backKnee;
    Offset backAnkle;
    if (action == FighterAction.flyingKick) {
      backKnee = Offset(backHip.dx - 10, backHip.dy + 14);
      backAnkle = Offset(backHip.dx - 18, backHip.dy + 22);
    } else if (action == FighterAction.sweep && !isInWindup) {
      backKnee = Offset(backHip.dx - 10, size.y - 16);
      backAnkle = Offset(backHip.dx - 2, size.y - 6);
    } else {
      final s = stride * (stance == FighterStance.running ? 14 : 7);
      final lift = math.max(0.0, -strideCos) * (stance == FighterStance.running ? 8 : 3);
      backKnee = Offset(backHip.dx - 4 - s * 0.45, hipCenter.dy + 21 - lift * 0.5);
      backAnkle = Offset(backHip.dx - 11 - s, size.y - 6 - lift);
    }
    _drawLimb(canvas, backHip, backKnee, 15, 11.5, giDark, outlineColor);
    _drawLimb(canvas, backKnee, backAnkle, 11, 8.5, giDark, outlineColor);
    _drawFoot(canvas, backAnkle, skinShadow, wrapColor);

    // --- FRONT LEG / KICKS / SWEEP ---
    final frontHip = Offset(hipCenter.dx + 6, hipCenter.dy + 2);
    if ((action == FighterAction.kick || action == FighterAction.flyingKick) &&
        !isInWindup) {
      final ext = action == FighterAction.flyingKick ? 50.0 : 45.0;
      final kickKnee = Offset(frontHip.dx + ext * 0.48, frontHip.dy - 12);
      final kickAnkle = Offset(frontHip.dx + ext, frontHip.dy - 17);
      _drawLimb(canvas, frontHip, kickKnee, 15, 12, giBase, outlineColor);
      _drawLimb(canvas, kickKnee, kickAnkle, 11.5, 8.5, giBase, outlineColor);
      _drawFoot(canvas, kickAnkle, skinBase, wrapColor, angle: -0.35);

      if (isInActiveHitWindow) {
        canvas.drawArc(
          Rect.fromLTWH(frontHip.dx + 4, frontHip.dy - 40, ext + 16, 48),
          -0.95,
          1.45,
          false,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.65)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5
            ..strokeCap = StrokeCap.round,
        );
      }
    } else if (action == FighterAction.sweep && !isInWindup) {
      final sweepKnee = Offset(frontHip.dx + 22, size.y - 12);
      final sweepAnkle = Offset(frontHip.dx + 46, size.y - 7);
      _drawLimb(canvas, frontHip, sweepKnee, 14.5, 11, giBase, outlineColor);
      _drawLimb(canvas, sweepKnee, sweepAnkle, 10.5, 8, giBase, outlineColor);
      _drawFoot(canvas, sweepAnkle, skinBase, wrapColor, angle: -0.15);

      if (isInActiveHitWindow) {
        canvas.drawLine(
          Offset(frontHip.dx + 4, size.y - 4),
          Offset(sweepAnkle.dx + 12, size.y - 4),
          Paint()
            ..color = const Color(0xFFFF9F1C).withValues(alpha: 0.75)
            ..strokeWidth = 3.5
            ..strokeCap = StrokeCap.round,
        );
      }
    } else {
      final s = stride * (stance == FighterStance.running ? 14 : 7);
      final lift = math.max(0.0, strideCos) * (stance == FighterStance.running ? 8 : 3);
      final kneeX = frontHip.dx + (stance == FighterStance.running ? 10 : 8) + s * 0.55;
      final ankleX = frontHip.dx + (stance == FighterStance.running ? 14 : 11) + s;
      final frontKnee = Offset(kneeX, hipCenter.dy + 20 - lift * 0.5);
      final frontAnkle = Offset(ankleX, size.y - 6 - lift);
      _drawLimb(canvas, frontHip, frontKnee, 15, 11.5, giBase, outlineColor);
      _drawLimb(canvas, frontKnee, frontAnkle, 11, 8.5, giBase, outlineColor);
      _drawFoot(canvas, frontAnkle, skinBase, wrapColor);
    }

    // --- TORSO (Tapered Athletic Gi Jacket with V-Lapel & Shading) ---
    final torsoPath = Path()
      ..moveTo(shoulderCenter.dx - 13, shoulderCenter.dy)
      ..lineTo(shoulderCenter.dx + 13, shoulderCenter.dy)
      ..lineTo(hipCenter.dx + 12, hipCenter.dy + 6)
      ..lineTo(hipCenter.dx - 12, hipCenter.dy + 6)
      ..close();

    final torsoPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [giDark, giBase, giLight],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(torsoPath.getBounds());
    canvas.drawPath(torsoPath, torsoPaint);
    canvas.drawPath(
      torsoPath,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );

    // Gi lower skirt flap below belt
    final skirtPath = Path()
      ..moveTo(hipCenter.dx - 12, hipCenter.dy + 2)
      ..lineTo(hipCenter.dx + 12, hipCenter.dy + 2)
      ..lineTo(hipCenter.dx + 14, hipCenter.dy + 13)
      ..lineTo(hipCenter.dx - 14, hipCenter.dy + 13)
      ..close();
    canvas.drawPath(skirtPath, Paint()..color = giBase);
    canvas.drawPath(
      skirtPath,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // V-neck chest & overlapping Gi lapel
    final chestV = Path()
      ..moveTo(shoulderCenter.dx - 1, shoulderCenter.dy)
      ..lineTo(shoulderCenter.dx + 9, shoulderCenter.dy)
      ..lineTo(shoulderCenter.dx + 5, shoulderCenter.dy + 15)
      ..close();
    canvas.drawPath(chestV, Paint()..color = skinShadow);
    canvas.drawLine(
      Offset(shoulderCenter.dx - 1, shoulderCenter.dy),
      Offset(hipCenter.dx + 4, hipCenter.dy + 2),
      Paint()
        ..color = _shade(giColor, 0.5)
        ..strokeWidth = 2.0,
    );

    // Armored Samurai Cuirass & Pauldrons (Brute / Warlord)
    if (isArmored) {
      final platePaint = Paint()..color = _shade(giColor, 0.6);
      final trimPaint = Paint()
        ..color = beltColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      for (var i = 0; i < 3; i++) {
        final py = shoulderCenter.dy + 8 + i * 8.0;
        final plate = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(shoulderCenter.dx + 1, py),
            width: 24 - i * 1.5,
            height: 6,
          ),
          const Radius.circular(2),
        );
        canvas.drawRRect(plate, platePaint);
        canvas.drawRRect(plate, trimPaint);
      }
      // Sode shoulder pauldrons
      final pauldron = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(shoulderCenter.dx - 9, shoulderCenter.dy + 3),
          width: 15,
          height: 11,
        ),
        const Radius.circular(3),
      );
      canvas.drawRRect(pauldron, Paint()..color = beltColor.withValues(alpha: 0.9));
      canvas.drawRRect(
        pauldron,
        Paint()
          ..color = outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }

    // Obi Belt + Tied Knot + Swaying Tails
    final beltY = hipCenter.dy + 1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(hipCenter.dx, beltY), width: 25, height: 6.5),
        const Radius.circular(2),
      ),
      Paint()..color = beltColor,
    );
    final tailSway = math.sin(_animTime * 8.0) * 3.5 - stride * 4;
    canvas.drawLine(
      Offset(hipCenter.dx + 5, beltY + 2),
      Offset(hipCenter.dx + 2 + tailSway, beltY + 17),
      Paint()
        ..color = beltColor
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(hipCenter.dx + 8, beltY + 2),
      Offset(hipCenter.dx + 11 + tailSway * 0.7, beltY + 15),
      Paint()
        ..color = _shade(beltColor, 0.8)
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(hipCenter.dx + 6, beltY),
      3.5,
      Paint()..color = _shade(beltColor, 1.15),
    );

    // --- NECK & HEAD ---
    _drawLimb(canvas, neckBase, headCenter, 8, 7, skinShadow, outlineColor);

    // Flowing headband tails (behind head)
    if (!hasConicalHat && !hasWarlordHelm) {
      final tailWave = math.sin(_animTime * 9.5) * 5.0;
      final tail1 = Path()
        ..moveTo(headCenter.dx - 9, headCenter.dy - 3)
        ..quadraticBezierTo(
          headCenter.dx - 21,
          headCenter.dy - 2 + tailWave,
          headCenter.dx - 32,
          headCenter.dy + 5 + tailWave * 1.2,
        );
      final tail2 = Path()
        ..moveTo(headCenter.dx - 9, headCenter.dy - 1)
        ..quadraticBezierTo(
          headCenter.dx - 18,
          headCenter.dy + 4 - tailWave * 0.6,
          headCenter.dx - 27,
          headCenter.dy + 11 + tailWave * 0.7,
        );
      canvas.drawPath(
        tail1,
        Paint()
          ..color = beltColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        tail2,
        Paint()
          ..color = _shade(beltColor, 0.78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }

    // Sculpted head with slight jaw contour
    final headPath = Path()
      ..addOval(Rect.fromCircle(center: headCenter, radius: 10.5));
    canvas.drawPath(headPath, Paint()..color = skinBase);
    canvas.drawPath(
      headPath,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Hair & samurai topknot
    canvas.drawArc(
      Rect.fromCircle(center: headCenter, radius: 10.8),
      math.pi * 0.85,
      math.pi * 1.25,
      true,
      Paint()..color = hairColor,
    );
    if (!hasConicalHat && !hasWarlordHelm) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(headCenter.dx - 6, headCenter.dy - 11),
          width: 7,
          height: 5,
        ),
        Paint()..color = hairColor,
      );
      // Hachimaki headband
      canvas.drawRect(
        Rect.fromLTWH(headCenter.dx - 10.5, headCenter.dy - 5.5, 21, 3.6),
        Paint()..color = beltColor,
      );
    }

    // Focused eye & brow
    canvas.drawLine(
      Offset(headCenter.dx + 2, headCenter.dy - 1.5),
      Offset(headCenter.dx + 8, headCenter.dy - 0.5),
      Paint()
        ..color = outlineColor
        ..strokeWidth = 1.8,
    );
    canvas.drawCircle(
      Offset(headCenter.dx + 5.5, headCenter.dy + 0.5),
      1.3,
      Paint()
        ..color = hasWarlordHelm ? const Color(0xFFFFB703) : outlineColor,
    );

    // Shinobi face mask (Assassin)
    if (hasShinobiMask) {
      final mask = Path()
        ..moveTo(headCenter.dx - 8, headCenter.dy + 1)
        ..lineTo(headCenter.dx + 10.5, headCenter.dy + 1)
        ..quadraticBezierTo(
          headCenter.dx + 8,
          headCenter.dy + 11,
          headCenter.dx - 4,
          headCenter.dy + 10,
        )
        ..close();
      canvas.drawPath(mask, Paint()..color = giDark);
    }

    // Conical Bamboo Kasa Hat (Spearman)
    if (hasConicalHat) {
      final hat = Path()
        ..moveTo(headCenter.dx - 22, headCenter.dy - 4)
        ..lineTo(headCenter.dx + 1, headCenter.dy - 19)
        ..lineTo(headCenter.dx + 22, headCenter.dy - 4)
        ..close();
      canvas.drawPath(hat, Paint()..color = const Color(0xFFC29B61));
      canvas.drawPath(
        hat,
        Paint()
          ..color = outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    // Warlord Kabuto Helmet + Golden Crescent Crest
    if (hasWarlordHelm) {
      final helm = Path()
        ..moveTo(headCenter.dx - 15, headCenter.dy - 1)
        ..quadraticBezierTo(
          headCenter.dx,
          headCenter.dy - 18,
          headCenter.dx + 13,
          headCenter.dy - 3,
        )
        ..lineTo(headCenter.dx - 15, headCenter.dy - 1)
        ..close();
      canvas.drawPath(helm, Paint()..color = const Color(0xFF1F0C18));
      canvas.drawPath(
        helm,
        Paint()
          ..color = beltColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      // Golden crescent horns
      final crest = Path()
        ..moveTo(headCenter.dx + 4, headCenter.dy - 10)
        ..quadraticBezierTo(
          headCenter.dx - 2,
          headCenter.dy - 24,
          headCenter.dx - 10,
          headCenter.dy - 24,
        )
        ..moveTo(headCenter.dx + 4, headCenter.dy - 10)
        ..quadraticBezierTo(
          headCenter.dx + 12,
          headCenter.dy - 23,
          headCenter.dx + 18,
          headCenter.dy - 22,
        );
      canvas.drawPath(
        crest,
        Paint()
          ..color = const Color(0xFFFFB703)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // --- SPEAR WEAPON (Spearman) ---
    if (hasSpear) {
      final thrusting =
          (action == FighterAction.punch || action == FighterAction.kick) &&
          !isInWindup;
      final spearY = shoulderCenter.dy + 12;
      final startX = thrusting ? 12.0 : -4.0;
      final endX = thrusting ? 96.0 : 66.0;
      canvas.drawLine(
        Offset(startX, spearY),
        Offset(endX, spearY),
        Paint()
          ..color = const Color(0xFF6D4C41)
          ..strokeWidth = 3.5,
      );
      // Crimson spear tassel
      canvas.drawLine(
        Offset(endX - 4, spearY),
        Offset(endX - 8, spearY + 10),
        Paint()
          ..color = const Color(0xFFE63946)
          ..strokeWidth = 3,
      );
      final tip = Path()
        ..moveTo(endX, spearY - 4)
        ..lineTo(endX + 15, spearY)
        ..lineTo(endX, spearY + 4)
        ..close();
      canvas.drawPath(tip, Paint()..color = const Color(0xFFE0E6ED));
      canvas.drawPath(
        tip,
        Paint()
          ..color = outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    // --- FRONT ARM (drawn in front of torso) ---
    final frontShoulder = Offset(shoulderCenter.dx + 4, shoulderCenter.dy + 4);
    Offset frontElbow;
    Offset frontHand;

    if (action == FighterAction.punch && !isInWindup) {
      frontElbow = Offset(frontShoulder.dx + 20, frontShoulder.dy + 1);
      frontHand = Offset(frontShoulder.dx + 42, frontShoulder.dy);
    } else if (action == FighterAction.guard ||
        action == FighterAction.parrySuccess) {
      frontElbow = Offset(frontShoulder.dx + 12, frontShoulder.dy + 12);
      frontHand = Offset(frontShoulder.dx + 16, frontShoulder.dy - 9);
    } else if (action == FighterAction.bow) {
      frontElbow = Offset(frontShoulder.dx + 5, frontShoulder.dy + 17);
      frontHand = Offset(hipCenter.dx + 10, hipCenter.dy + 5);
    } else if (action == FighterAction.sweep && !isInWindup) {
      frontElbow = Offset(frontShoulder.dx + 12, frontShoulder.dy + 10);
      frontHand = Offset(frontShoulder.dx + 22, frontShoulder.dy + 14);
    } else if (stance == FighterStance.running) {
      frontElbow = Offset(
        frontShoulder.dx - 4 + stride * 10,
        frontShoulder.dy + 14,
      );
      frontHand = Offset(frontElbow.dx + 11, frontElbow.dy - 2 + stride * 4);
    } else {
      // Classic martial arts raised lead guard
      final windShift = isInWindup ? -10.0 : 0.0;
      frontElbow = Offset(frontShoulder.dx + 8 + windShift, frontShoulder.dy + 13);
      frontHand = Offset(frontShoulder.dx + 20 + windShift, frontShoulder.dy + 3);
    }

    _drawLimb(canvas, frontShoulder, frontElbow, 11.5, 9.5, giBase, outlineColor);
    _drawLimb(canvas, frontElbow, frontHand, 8.5, 6.5, skinBase, outlineColor);
    _drawFist(canvas, frontHand, skinBase, wrapColor);

    // Punch motion streak
    if (action == FighterAction.punch && isInActiveHitWindow) {
      canvas.drawLine(
        Offset(frontElbow.dx, frontHand.dy),
        Offset(frontHand.dx + 10, frontHand.dy),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.72)
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round,
      );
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

import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:material_ui/material_ui.dart';

import 'fighter.dart';

enum HawkOutcome { none, deflected, parried, dodged, hitPlayer }

/// Classic Karateka set-piece: the Warlord's Hawk swoops at head height.
/// Players can intercept it with a timed strike, parry it, or duck under it with a sweep.
class WarlordHawkComponent extends PositionComponent {
  WarlordHawkComponent({
    required this.floorY,
    required this.fromRight,
    this.arenaWidth = 820,
    this.speed = 340,
    this.damage = 14,
  }) : super(
         position: Vector2(fromRight ? arenaWidth + 24 : -24, floorY - 78),
         size: Vector2(44, 24),
         anchor: Anchor.center,
         priority: 22,
       );

  final double floorY;
  final bool fromRight;
  final double arenaWidth;
  final double speed;
  final double damage;

  double _warningTimer = 0.55;
  double _animTime = 0;
  bool resolved = false;
  bool deflected = false;

  bool get isWarning => _warningTimer > 0;

  @override
  void update(double dt) {
    super.update(dt);
    _animTime += dt;

    if (_warningTimer > 0) {
      _warningTimer = math.max(0, _warningTimer - dt);
      return;
    }

    if (deflected) {
      final retreatDir = fromRight ? 1.0 : -1.0;
      position.x += retreatDir * speed * 1.15 * dt;
      position.y -= 170 * dt;
      if (position.y < -40 || position.x < -60 || position.x > arenaWidth + 60) {
        removeFromParent();
      }
      return;
    }

    final dir = fromRight ? -1.0 : 1.0;
    position.x += dir * speed * dt;
    position.y = floorY - 78 + math.sin(_animTime * 11) * 5.0;

    if (position.x < -70 || position.x > arenaWidth + 70) {
      removeFromParent();
    }
  }

  /// Evaluates interaction between the swooping hawk and the player.
  HawkOutcome checkInteraction(FighterComponent player) {
    if (resolved || isWarning || !player.isAlive) return HawkOutcome.none;

    final dx = (position.x - player.position.x).abs();

    // Player intercepts with a mid/high strike at slightly extended range
    if (dx <= 74 &&
        player.isInActiveHitWindow &&
        player.attackHeight != StrikeHeight.low) {
      resolved = true;
      deflected = true;
      player.posture = (player.posture + 15).clamp(0, player.maxPosture);
      return HawkOutcome.deflected;
    }

    // Close-range contact check
    if (dx > 34) return HawkOutcome.none;

    // Low sweep ducks safely beneath the hawk's flight path
    if (player.action == FighterAction.sweep) {
      resolved = true;
      return HawkOutcome.dodged;
    }

    // Timed parry deflects the hawk
    if (player.isParryWindowActive) {
      resolved = true;
      deflected = true;
      player.onParryLanded();
      return HawkOutcome.parried;
    }

    // Otherwise the hawk strikes the player
    resolved = true;
    final knockbackDir = fromRight ? -1.0 : 1.0;
    player.takeHit(
      damage,
      height: StrikeHeight.high,
      knockbackDir: knockbackDir,
    );
    return HawkOutcome.hitPlayer;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    // Edge warning indicator while telegraphing
    if (isWarning) {
      final pulse = 0.45 + 0.55 * math.sin(_animTime * 20).abs();
      final markerX = fromRight ? -26.0 : size.x + 26.0;
      canvas.drawCircle(
        Offset(markerX, size.y / 2),
        12,
        Paint()..color = const Color(0xFFE63946).withValues(alpha: pulse * 0.75),
      );
      return;
    }

    canvas.save();
    if (fromRight != deflected) {
      canvas.translate(size.x, 0);
      canvas.scale(-1, 1);
    }

    final flap = math.sin(_animTime * 22) * 10.0;
    final bodyPaint = Paint()..color = const Color(0xFF1F1B24);
    final wingPaint = Paint()..color = const Color(0xFF4A2C2A);
    final beakPaint = Paint()..color = const Color(0xFFF4D35E);

    // Wings
    final upperWing = Path()
      ..moveTo(16, 12)
      ..quadraticBezierTo(6, -6 - flap, -6, 4 - flap)
      ..lineTo(10, 14)
      ..close();
    canvas.drawPath(upperWing, wingPaint);

    final lowerWing = Path()
      ..moveTo(22, 12)
      ..quadraticBezierTo(16, 22 + flap * 0.6, 4, 20 + flap * 0.6)
      ..lineTo(18, 15)
      ..close();
    canvas.drawPath(lowerWing, wingPaint);

    // Body
    canvas.drawOval(const Rect.fromLTWH(10, 7, 24, 10), bodyPaint);
    // Beak
    final beak = Path()
      ..moveTo(33, 10)
      ..lineTo(42, 13)
      ..lineTo(33, 15)
      ..close();
    canvas.drawPath(beak, beakPaint);
    // Eye
    canvas.drawCircle(
      const Offset(30, 11),
      1.6,
      Paint()..color = const Color(0xFFE63946),
    );

    canvas.restore();
  }
}

enum PortcullisState { open, falling, closed, raising }

/// Classic Karateka falling iron gate hazard during fortress transitions.
/// Cycles between open, fast slam-down, closed, and slow lift.
class PortcullisGateComponent extends PositionComponent {
  PortcullisGateComponent({
    required this.gateX,
    required this.floorY,
    this.openDuration = 1.45,
    this.closedDuration = 0.75,
    this.onSlam,
  }) : super(
         position: Vector2(gateX, 0),
         size: Vector2(52, floorY),
         anchor: Anchor.topCenter,
         priority: 18,
       );

  final double gateX;
  final double floorY;
  final double openDuration;
  final double closedDuration;
  final VoidCallback? onSlam;

  PortcullisState state = PortcullisState.open;
  double _stateTimer = 0;

  /// Normalized drop progress: 0.0 = fully raised (safe), 1.0 = slammed shut.
  double dropProgress = 0.0;
  bool _hasCrushedThisCycle = false;

  bool get isOpenForPassage => dropProgress < 0.48;
  bool get isCrushing =>
      state == PortcullisState.falling && dropProgress >= 0.55;
  bool get isBlocking => dropProgress >= 0.48;

  @override
  void update(double dt) {
    super.update(dt);
    switch (state) {
      case PortcullisState.open:
        _stateTimer += dt;
        if (_stateTimer >= openDuration) {
          _stateTimer = 0;
          _hasCrushedThisCycle = false;
          state = PortcullisState.falling;
        }
      case PortcullisState.falling:
        dropProgress = (dropProgress + dt * 4.2).clamp(0.0, 1.0);
        if (dropProgress >= 1.0) {
          state = PortcullisState.closed;
          _stateTimer = 0;
          onSlam?.call();
        }
      case PortcullisState.closed:
        _stateTimer += dt;
        if (_stateTimer >= closedDuration) {
          _stateTimer = 0;
          state = PortcullisState.raising;
        }
      case PortcullisState.raising:
        dropProgress = (dropProgress - dt * 0.95).clamp(0.0, 1.0);
        if (dropProgress <= 0.0) {
          state = PortcullisState.open;
          _stateTimer = 0;
        }
    }
  }

  /// Checks whether the gate crushes or physically blocks the player.
  /// Returns true if the player was crushed on this frame.
  bool checkPlayerCollision(FighterComponent player) {
    if (!player.isAlive) return false;
    final dx = player.position.x - gateX;

    if (isCrushing && dx.abs() <= 28 && !_hasCrushedThisCycle) {
      _hasCrushedThisCycle = true;
      player.takeHit(
        28,
        height: StrikeHeight.high,
        knockbackDir: dx <= 0 ? -1.0 : 1.0,
      );
      player.position.x = dx <= 0 ? gateX - 40 : gateX + 40;
      return true;
    }

    // Physical barrier when closed
    if (isBlocking && dx.abs() < 30) {
      player.position.x = dx <= 0 ? gateX - 30 : gateX + 30;
    }
    return false;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    // Stone archway pillars
    final stonePaint = Paint()..color = const Color(0xFF2B2834);
    canvas.drawRect(Rect.fromLTWH(0, 0, 10, floorY), stonePaint);
    canvas.drawRect(Rect.fromLTWH(size.x - 10, 0, 10, floorY), stonePaint);
    canvas.drawRect(Rect.fromLTWH(-4, 0, size.x + 8, 22), stonePaint);

    // Danger floor shadow beneath gate
    if (state == PortcullisState.falling ||
        (state == PortcullisState.open && _stateTimer > openDuration * 0.7)) {
      canvas.drawRect(
        Rect.fromLTWH(8, floorY - 5, size.x - 16, 5),
        Paint()..color = const Color(0xFFE63946).withValues(alpha: 0.7),
      );
    }

    // Iron portcullis grate
    final minBottomY = 128.0;
    final bottomY = minBottomY + (floorY - minBottomY) * dropProgress;
    final ironPaint = Paint()
      ..color = const Color(0xFF6C757D)
      ..strokeWidth = 4;

    // Vertical iron spikes
    for (double x = 14; x <= size.x - 14; x += 8) {
      canvas.drawLine(Offset(x, 18), Offset(x, bottomY - 6), ironPaint);
      final spike = Path()
        ..moveTo(x - 3, bottomY - 8)
        ..lineTo(x, bottomY)
        ..lineTo(x + 3, bottomY - 8)
        ..close();
      canvas.drawPath(spike, Paint()..color = const Color(0xFFADB5BD));
    }

    // Horizontal crossbars
    for (double y = bottomY - 26; y >= 24; y -= 34) {
      canvas.drawLine(
        Offset(10, y),
        Offset(size.x - 10, y),
        Paint()
          ..color = const Color(0xFF495057)
          ..strokeWidth = 5,
      );
    }
  }
}

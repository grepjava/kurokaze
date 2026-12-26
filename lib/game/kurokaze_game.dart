import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'effects.dart';
import 'fighter.dart';

class KurokazeHudState {
  const KurokazeHudState({
    required this.playerHealth,
    required this.playerMaxHealth,
    required this.playerPosture,
    required this.playerMaxPosture,
    required this.enemyHealth,
    required this.enemyMaxHealth,
    required this.enemyPosture,
    required this.enemyMaxPosture,
    required this.stance,
    required this.stage,
    required this.totalStages,
    required this.comboCount,
    required this.respectBonus,
    required this.canBow,
    required this.tutorialPrompt,
    required this.gameOver,
    required this.victory,
  });

  final double playerHealth;
  final double playerMaxHealth;
  final double playerPosture;
  final double playerMaxPosture;
  final double enemyHealth;
  final double enemyMaxHealth;
  final double enemyPosture;
  final double enemyMaxPosture;
  final FighterStance stance;
  final int stage;
  final int totalStages;
  final int comboCount;
  final bool respectBonus;
  final bool canBow;
  final String? tutorialPrompt;
  final bool gameOver;
  final bool victory;
}

class KurokazeGame extends FlameGame with KeyboardEvents {
  KurokazeGame()
    : super(
        camera: CameraComponent.withFixedResolution(width: 820, height: 420),
      );

  static const int totalStages = 3;
  static const double arenaWidth = 820;
  static const double arenaHeight = 420;
  static const double floorY = 340;
  static const double arenaLeft = 60;
  static const double arenaRight = 760;

  late FighterComponent player;
  late FighterComponent enemy;

  int currentStage = 1;
  bool gameOver = false;
  bool victory = false;

  bool _leftHeld = false;
  bool _rightHeld = false;
  double _enemyAiCooldown = 0.65;
  double _enemyGuardTimer = 0;
  double _stageTransitionTimer = 0;

  // Combat feel ("juice") state
  double _hitStopTimer = 0;
  double _shakeTimer = 0;
  double _shakeIntensity = 0;
  double _cameraZoom = 1.0;
  double _targetZoom = 1.0;
  final math.Random _rng = math.Random();

  // Interactive contextual onboarding (0..3, 4 = done)
  int _tutorialStep = 0;
  bool _tutorialSkipped = false;

  // Combo & Karateka bow state
  int _comboCount = 0;
  double _comboResetTimer = 0;
  bool _hasStruckInStage = false;
  bool _hasBowedInStage = false;
  bool _respectBonus = false;
  double _dustTimer = 0;

  final ValueNotifier<KurokazeHudState> hudState = ValueNotifier(
    const KurokazeHudState(
      playerHealth: 100,
      playerMaxHealth: 100,
      playerPosture: 100,
      playerMaxPosture: 100,
      enemyHealth: 100,
      enemyMaxHealth: 100,
      enemyPosture: 100,
      enemyMaxPosture: 100,
      stance: FighterStance.fighting,
      stage: 1,
      totalStages: totalStages,
      comboCount: 0,
      respectBonus: false,
      canBow: true,
      tutorialPrompt: 'STEP 1/4: MOVE CLOSER (◀ / ▶)',
      gameOver: false,
      victory: false,
    ),
  );

  @override
  Color backgroundColor() => const Color(0xFF0D0A14);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    camera.viewfinder.anchor = Anchor.center;
    camera.viewfinder.position = Vector2(arenaWidth / 2, arenaHeight / 2);
    _spawnStage(1, resetPlayerHealth: true);
  }

  void skipTutorial() {
    _tutorialSkipped = true;
    _publishHud();
  }

  String? get _currentTutorialPrompt {
    if (_tutorialSkipped || currentStage != 1 || gameOver || victory) {
      return null;
    }
    return switch (_tutorialStep) {
      0 => 'STEP 1/4: MOVE CLOSER (◀ / ▶)',
      1 => 'STEP 2/4: TAP PARRY ON ENEMY GLINT',
      2 => 'STEP 3/4: USE SWEEP TO BREAK GUARD',
      3 => 'STEP 4/4: SWITCH STANCE TO SPRINT',
      _ => null,
    };
  }

  void _advanceTutorial(int completedStep) {
    if (!_tutorialSkipped && _tutorialStep == completedStep) {
      _tutorialStep += 1;
    }
  }

  void restart() {
    gameOver = false;
    victory = false;
    _stageTransitionTimer = 0;
    _hitStopTimer = 0;
    _shakeTimer = 0;
    _spawnStage(1, resetPlayerHealth: true);
  }

  void _spawnStage(int stage, {required bool resetPlayerHealth}) {
    currentStage = stage;
    final previousHealth = resetPlayerHealth ? 100.0 : player.health;

    world.removeAll(world.children.toList());
    world.add(_FortressBackdrop(stage: stage));
    world.add(
      AmbientPetalsComponent(arenaWidth: 820, arenaHeight: 420, stage: stage),
    );

    player = FighterComponent(
      isPlayer: true,
      giColor: const Color(0xFFF3EFE6),
      beltColor: const Color(0xFFD62828),
      position: Vector2(180, floorY),
      maxHealth: 100,
      maxPosture: 100,
    )..health = previousHealth;

    final isBoss = stage == totalStages;
    enemy = FighterComponent(
      isPlayer: false,
      giColor: isBoss ? const Color(0xFF2B1B2E) : const Color(0xFF2E3A59),
      beltColor: isBoss ? const Color(0xFFFFB703) : const Color(0xFF9E2A2B),
      position: Vector2(580, floorY),
      maxHealth: isBoss ? 140 : 80 + (stage - 1) * 20,
      maxPosture: isBoss ? 120 : 80 + (stage - 1) * 15,
    )..facingRight = false;

    world.addAll([player, enemy]);
    _enemyAiCooldown = 0.85;
    _enemyGuardTimer = 0;
    _comboCount = 0;
    _comboResetTimer = 0;
    _hasStruckInStage = false;
    _hasBowedInStage = false;
    _respectBonus = false;
    _cameraZoom = 1.0;
    _targetZoom = 1.0;
    camera.viewfinder.zoom = 1.0;
    camera.viewfinder.position = Vector2(arenaWidth / 2, arenaHeight / 2);
    _publishHud();
  }

  void setMoveLeft(bool held) {
    _leftHeld = held;
    if (held) _advanceTutorial(0);
  }

  void setMoveRight(bool held) {
    _rightHeld = held;
    if (held) _advanceTutorial(0);
  }

  void setGuard(bool held) {
    if (gameOver || victory) {
      player.setGuard(false);
      return;
    }
    if (held) _advanceTutorial(1);
    player.setGuard(held);
    _publishHud();
  }

  void toggleStance() {
    if (gameOver || victory) return;
    _advanceTutorial(3);
    player.toggleStance();
    _publishHud();
  }

  void bow() {
    if (gameOver || victory || _hasStruckInStage || _hasBowedInStage) return;
    if (player.isBusy || !player.isAlive || !enemy.isAlive) return;
    _hasBowedInStage = true;
    player.startBow();
    if (!enemy.isBusy) {
      enemy.startBow();
      _respectBonus = true;
      player.damageMultiplier = 1.2;
      _spawnCallout(
        Vector2(player.position.x, floorY - 126),
        'RESPECT +20% KI',
        const Color(0xFFF4D35E),
      );
      HapticFeedback.lightImpact();
    }
    _publishHud();
  }

  void punch() {
    if (gameOver || victory) return;
    player.startPunch();
  }

  void kick() {
    if (gameOver || victory) return;
    player.startKick();
  }

  void sweep() {
    if (gameOver || victory) return;
    _advanceTutorial(2);
    player.startSweep();
  }

  /// Swipe gesture helper for touch screens:
  /// - swipe down: Sweep
  /// - swipe toward enemy: Sprint + Flying Kick (or toggle run stance)
  /// - swipe away from enemy: Quick Guard/Parry pulse
  void handleArenaSwipe(Offset velocity) {
    if (gameOver || victory) return;
    if (velocity.dy.abs() > velocity.dx.abs()) {
      if (velocity.dy > 180) {
        sweep();
      } else if (velocity.dy < -180) {
        kick();
      }
      return;
    }
    final towardEnemy = player.facingRight ? velocity.dx > 180 : velocity.dx < -180;
    if (towardEnemy) {
      if (player.stance != FighterStance.running) {
        toggleStance();
      } else {
        player.startFlyingKick();
      }
    } else if (velocity.dx.abs() > 180) {
      setGuard(true);
      Future<void>.delayed(const Duration(milliseconds: 220), () {
        setGuard(false);
      });
    }
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    _leftHeld =
        keysPressed.contains(LogicalKeyboardKey.arrowLeft) ||
        keysPressed.contains(LogicalKeyboardKey.keyA);
    _rightHeld =
        keysPressed.contains(LogicalKeyboardKey.arrowRight) ||
        keysPressed.contains(LogicalKeyboardKey.keyD);

    final guardDown =
        keysPressed.contains(LogicalKeyboardKey.arrowDown) ||
        keysPressed.contains(LogicalKeyboardKey.keyS) ||
        keysPressed.contains(LogicalKeyboardKey.shiftLeft) ||
        keysPressed.contains(LogicalKeyboardKey.shiftRight);
    setGuard(guardDown);

    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.space) {
        toggleStance();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyJ ||
          event.logicalKey == LogicalKeyboardKey.keyZ) {
        punch();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyK ||
          event.logicalKey == LogicalKeyboardKey.keyX) {
        kick();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyL ||
          event.logicalKey == LogicalKeyboardKey.keyC) {
        sweep();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyB) {
        bow();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyR &&
          (gameOver || victory)) {
        restart();
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.handled;
  }

  @override
  void update(double dt) {
    _updateCameraShake(dt);

    // Hit-stop freezes fighters & AI for tactile impact weight
    if (_hitStopTimer > 0) {
      _hitStopTimer = math.max(0, _hitStopTimer - dt);
      return;
    }

    super.update(dt);

    if (gameOver || victory) return;

    if (_comboResetTimer > 0) {
      _comboResetTimer -= dt;
      if (_comboResetTimer <= 0) {
        _comboCount = 0;
      }
    }

    if (!enemy.isAlive) {
      player.moveDirection = (_rightHeld ? 1 : 0) - (_leftHeld ? 1 : 0);
      _clampPositions();
      _stageTransitionTimer += dt;
      if (_stageTransitionTimer >= 1.5) {
        _stageTransitionTimer = 0;
        if (currentStage < totalStages) {
          _spawnStage(currentStage + 1, resetPlayerHealth: false);
        } else {
          victory = true;
          _publishHud();
        }
      }
      return;
    }

    // Player movement
    player.moveDirection = (_rightHeld ? 1 : 0) - (_leftHeld ? 1 : 0);
    player.facingRight = enemy.position.x >= player.position.x;
    enemy.facingRight = player.position.x >= enemy.position.x;

    // Running dust puffs
    if (player.stance == FighterStance.running &&
        player.moveDirection != 0 &&
        !player.isBusy) {
      _dustTimer -= dt;
      if (_dustTimer <= 0) {
        _dustTimer = 0.14;
        world.add(
          SparkBurstComponent(
            origin: Vector2(player.position.x, floorY - 2),
            primaryColor: const Color(0xFFB5A397),
            secondaryColor: const Color(0xFF7D6E66),
            count: 4,
            speedMin: 20,
            speedMax: 70,
            directionBiasX: -player.moveDirection * 40,
            gravity: 120,
            lifeMin: 0.14,
            lifeMax: 0.24,
            sizeMin: 2.0,
            sizeMax: 4.0,
          ),
        );
      }
    }

    // Classic Karateka health regen when standing back and not engaged
    final dist = (enemy.position.x - player.position.x).abs();
    if (dist > 145 &&
        player.action == FighterAction.idle &&
        player.health < player.maxHealth) {
      player.health = (player.health + 4 * dt).clamp(0, player.maxHealth);
    }

    // Enemy AI
    _updateEnemyAi(dt, dist);

    // Resolve strikes
    _resolveAttack(attacker: player, defender: enemy);
    _resolveAttack(attacker: enemy, defender: player);

    _clampPositions();

    if (!player.isAlive) {
      gameOver = true;
      _triggerHitStop(0.11);
      _triggerShake(9.0, 0.26);
      HapticFeedback.heavyImpact();
    }
    _publishHud();
  }

  void _updateEnemyAi(double dt, double dist) {
    if (enemy.isBusy || !enemy.isAlive) {
      enemy.moveDirection = 0;
      return;
    }

    if (_enemyGuardTimer > 0) {
      _enemyGuardTimer -= dt;
      enemy.setGuard(_enemyGuardTimer > 0);
      enemy.moveDirection = 0;
      return;
    }

    _enemyAiCooldown -= dt;
    final dirToPlayer = player.position.x < enemy.position.x ? -1.0 : 1.0;

    // Occasionally raise guard when the player telegraphs an attack on higher stages
    if (player.isInWindup &&
        dist < 90 &&
        currentStage >= 2 &&
        _enemyAiCooldown <= 0.15 &&
        _rng.nextDouble() < 0.04 * currentStage) {
      _enemyGuardTimer = 0.42;
      enemy.setGuard(true);
      enemy.moveDirection = 0;
      return;
    }

    if (dist > 78) {
      enemy.moveDirection = dirToPlayer;
    } else if (dist < 44) {
      enemy.moveDirection = -dirToPlayer;
    } else {
      enemy.moveDirection = 0;
      if (_enemyAiCooldown <= 0) {
        final aggression = 0.62 - (currentStage - 1) * 0.11;
        _enemyAiCooldown = math.max(0.32, aggression);
        final roll = _rng.nextDouble();
        if (currentStage >= 2 &&
            (player.action == FighterAction.guard || roll < 0.22) &&
            dist <= 72) {
          enemy.startSweep();
        } else if (dist > 60) {
          enemy.startKick();
        } else {
          enemy.startPunch();
        }
      }
    }
  }

  void _resolveAttack({
    required FighterComponent attacker,
    required FighterComponent defender,
  }) {
    if (!attacker.isInActiveHitWindow || attacker.hasLandedHitThisSwing) {
      return;
    }
    final dist = (attacker.position.x - defender.position.x).abs();
    if (dist > attacker.attackReach) return;

    attacker.hasLandedHitThisSwing = true;
    _hasStruckInStage = true;

    // Classic Karateka Easter egg: attacking an enemy while they bow enrages them!
    if (attacker.isPlayer && defender.action == FighterAction.bow) {
      defender.damageMultiplier = 1.25;
      _spawnCallout(
        Vector2(defender.position.x, floorY - 128),
        'DISRESPECT! ENRAGED',
        const Color(0xFFE63946),
      );
    }

    final knockbackDir = attacker.facingRight ? 1.0 : -1.0;
    final impactY = switch (attacker.attackHeight) {
      StrikeHeight.high => floorY - 76,
      StrikeHeight.low => floorY - 16,
      StrikeHeight.mid => floorY - 62,
    };
    final impactPos = Vector2(
      (attacker.position.x + defender.position.x) / 2,
      impactY,
    );

    final outcome = defender.takeHit(
      attacker.attackDamage,
      height: attacker.attackHeight,
      knockbackDir: knockbackDir,
    );

    switch (outcome) {
      case HitOutcome.parried:
        attacker.onAttackParried(knockbackDir: -knockbackDir);
        _triggerHitStop(0.10);
        _triggerShake(7.5, 0.20);
        _targetZoom = 1.07;
        HapticFeedback.heavyImpact();
        world.add(
          ShockwaveComponent(
            position: impactPos,
            color: const Color(0xFFF4D35E),
            maxRadius: 64,
          ),
        );
        world.add(
          SparkBurstComponent(
            origin: impactPos,
            primaryColor: const Color(0xFFF4D35E),
            secondaryColor: const Color(0xFFFFFFFF),
            count: 16,
            speedMin: 120,
            speedMax: 320,
          ),
        );
        _spawnCallout(
          Vector2(defender.position.x, floorY - 122),
          'PARRY!',
          const Color(0xFFF4D35E),
        );

      case HitOutcome.guardBroken:
        _triggerHitStop(0.11);
        _triggerShake(8.5, 0.22);
        HapticFeedback.heavyImpact();
        world.add(
          ShockwaveComponent(
            position: impactPos,
            color: const Color(0xFFFF9F1C),
            maxRadius: 72,
          ),
        );
        world.add(
          SparkBurstComponent(
            origin: impactPos,
            primaryColor: const Color(0xFFFF9F1C),
            secondaryColor: const Color(0xFFE63946),
            count: 18,
            directionBiasX: knockbackDir * 90,
          ),
        );
        _spawnCallout(
          Vector2(defender.position.x, floorY - 124),
          'GUARD BREAK!',
          const Color(0xFFFF9F1C),
        );

      case HitOutcome.blocked:
        _triggerHitStop(0.03);
        _triggerShake(2.5, 0.08);
        HapticFeedback.lightImpact();
        world.add(
          SparkBurstComponent(
            origin: impactPos,
            primaryColor: const Color(0xFF90E0EF),
            secondaryColor: const Color(0xFFFFFFFF),
            count: 7,
            speedMin: 70,
            speedMax: 180,
          ),
        );

      case HitOutcome.counterHit:
        if (attacker.isPlayer) {
          _comboCount += 1;
          _comboResetTimer = 2.2;
        } else {
          _comboCount = 0;
        }
        _triggerHitStop(defender.isAlive ? 0.08 : 0.12);
        _triggerShake(defender.isAlive ? 7.0 : 10.0, 0.22);
        HapticFeedback.heavyImpact();
        world.add(
          SparkBurstComponent(
            origin: impactPos,
            primaryColor: const Color(0xFFE63946),
            secondaryColor: const Color(0xFFF4D35E),
            count: 16,
            directionBiasX: knockbackDir * 110,
          ),
        );
        _spawnCallout(
          Vector2(defender.position.x, floorY - 122),
          defender.isAlive ? 'COUNTER!' : 'K.O.!',
          const Color(0xFFE63946),
        );

      case HitOutcome.hit:
        if (attacker.isPlayer) {
          _comboCount += 1;
          _comboResetTimer = 2.2;
        } else {
          _comboCount = 0;
        }
        final isHeavy =
            attacker.action == FighterAction.kick ||
            attacker.action == FighterAction.flyingKick ||
            attacker.action == FighterAction.sweep;
        _triggerHitStop(defender.isAlive ? (isHeavy ? 0.065 : 0.045) : 0.12);
        _triggerShake(
          defender.isAlive ? (isHeavy ? 5.5 : 3.5) : 10.0,
          isHeavy ? 0.16 : 0.11,
        );
        HapticFeedback.mediumImpact();
        world.add(
          SparkBurstComponent(
            origin: impactPos,
            primaryColor: const Color(0xFFE63946),
            secondaryColor: const Color(0xFFFFFFFF),
            count: isHeavy ? 13 : 9,
            directionBiasX: knockbackDir * 85,
          ),
        );
        if (!defender.isAlive) {
          _targetZoom = 1.10;
          _spawnCallout(
            Vector2(defender.position.x, floorY - 122),
            'K.O.!',
            const Color(0xFFF4D35E),
          );
        } else if (attacker.action == FighterAction.sweep) {
          _spawnCallout(
            Vector2(defender.position.x, floorY - 118),
            'SWEEP!',
            const Color(0xFFFF9F1C),
          );
        }
    }
  }

  void _triggerHitStop(double duration) {
    if (duration > _hitStopTimer) {
      _hitStopTimer = duration;
    }
  }

  void _triggerShake(double intensity, double duration) {
    if (intensity >= _shakeIntensity) {
      _shakeIntensity = intensity;
      _shakeTimer = duration;
    }
  }

  void _updateCameraShake(double dt) {
    // Smoothly return cinematic zoom to 1.0
    _cameraZoom += (_targetZoom - _cameraZoom) * (dt * 12).clamp(0.0, 1.0);
    _targetZoom += (1.0 - _targetZoom) * (dt * 3.5).clamp(0.0, 1.0);
    camera.viewfinder.zoom = _cameraZoom;

    final base = Vector2(arenaWidth / 2, arenaHeight / 2);
    if (_shakeTimer > 0) {
      _shakeTimer = math.max(0, _shakeTimer - dt);
      final decay = (_shakeTimer / 0.22).clamp(0.0, 1.0);
      final mag = _shakeIntensity * decay;
      camera.viewfinder.position = Vector2(
        base.x + (_rng.nextDouble() * 2 - 1) * mag,
        base.y + (_rng.nextDouble() * 2 - 1) * mag,
      );
      if (_shakeTimer == 0) {
        _shakeIntensity = 0;
        camera.viewfinder.position = base;
      }
    } else {
      camera.viewfinder.position = base;
    }
  }

  void _spawnCallout(Vector2 pos, String text, Color color) {
    world.add(FloatingCalloutComponent(position: pos, text: text, color: color));
  }

  void _clampPositions() {
    player.position.x = player.position.x.clamp(arenaLeft, arenaRight);
    enemy.position.x = enemy.position.x.clamp(arenaLeft, arenaRight);

    if (player.isAlive && enemy.isAlive) {
      const minSep = 38.0;
      final delta = enemy.position.x - player.position.x;
      if (delta.abs() < minSep) {
        final push = (minSep - delta.abs()) / 2;
        if (delta >= 0) {
          player.position.x -= push;
          enemy.position.x += push;
        } else {
          player.position.x += push;
          enemy.position.x -= push;
        }
      }
    }
  }

  void _publishHud() {
    hudState.value = KurokazeHudState(
      playerHealth: player.health,
      playerMaxHealth: player.maxHealth,
      playerPosture: player.posture,
      playerMaxPosture: player.maxPosture,
      enemyHealth: enemy.health,
      enemyMaxHealth: enemy.maxHealth,
      enemyPosture: enemy.posture,
      enemyMaxPosture: enemy.maxPosture,
      stance: player.stance,
      stage: currentStage,
      totalStages: totalStages,
      comboCount: _comboCount,
      respectBonus: _respectBonus,
      canBow: !_hasStruckInStage && !_hasBowedInStage && !gameOver && !victory,
      tutorialPrompt: _currentTutorialPrompt,
      gameOver: gameOver,
      victory: victory,
    );
  }
}

class _FortressBackdrop extends PositionComponent {
  _FortressBackdrop({required this.stage})
    : super(position: Vector2.zero(), size: Vector2(820, 420), priority: -10);

  final int stage;

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    // Stage-themed fortress palette
    final skyColors = switch (stage) {
      2 => const [Color(0xFF151C2C), Color(0xFF23324D), Color(0xFF1A1E2E)],
      3 => const [Color(0xFF240F1B), Color(0xFF4A1828), Color(0xFF241118)],
      _ => const [Color(0xFF1F162D), Color(0xFF3A1F3D), Color(0xFF221626)],
    };

    final wallPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: skyColors,
      ).createShader(Rect.fromLTWH(0, 0, size.x, KurokazeGame.floorY));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, KurokazeGame.floorY), wallPaint);

    // Moon / lantern glow
    final moonCenter = const Offset(660, 92);
    canvas.drawCircle(
      moonCenter,
      54,
      Paint()..color = const Color(0xFFF4D35E).withValues(alpha: 0.12),
    );
    canvas.drawCircle(
      moonCenter,
      34,
      Paint()..color = const Color(0xFFF4D35E).withValues(alpha: 0.85),
    );

    // Shoji pillars & beams
    final pillarPaint = Paint()..color = const Color(0xFF150E1B);
    for (double x = 80; x < size.x; x += 180) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 18, KurokazeGame.floorY), pillarPaint);
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, 14), pillarPaint);

    // Tatami / stone floor
    canvas.drawRect(
      Rect.fromLTWH(
        0,
        KurokazeGame.floorY,
        size.x,
        size.y - KurokazeGame.floorY,
      ),
      Paint()..color = const Color(0xFF3E2F2B),
    );
    canvas.drawLine(
      const Offset(0, KurokazeGame.floorY),
      Offset(size.x, KurokazeGame.floorY),
      Paint()
        ..color = const Color(0xFF9E2A2B)
        ..strokeWidth = 3,
    );
  }
}

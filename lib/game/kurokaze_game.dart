import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'effects.dart';
import 'fighter.dart';
import 'hazards.dart';
import 'progression.dart';
import 'sound_controller.dart';
import 'stage_config.dart';
import 'telemetry.dart';

enum StagePhase { fighting, advancing }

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
    required this.mode,
    required this.stageName,
    required this.enemyName,
    required this.comboCount,
    required this.sessionKiEarned,
    required this.respectBonus,
    required this.isRegenerating,
    required this.canBow,
    required this.tutorialPrompt,
    required this.phasePrompt,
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
  final GameMode mode;
  final String stageName;
  final String enemyName;
  final int comboCount;
  final int sessionKiEarned;
  final bool respectBonus;
  final bool isRegenerating;
  final bool canBow;
  final String? tutorialPrompt;
  final String? phasePrompt;
  final bool gameOver;
  final bool victory;
}

class KurokazeGame extends FlameGame with KeyboardEvents {
  KurokazeGame({
    this.mode = GameMode.campaign,
    this.difficulty = Difficulty.normal,
    this.startStage = 1,
    this.equippedScrolls = const [TechniqueScroll.ironPalm],
    this.cosmetic = GiCosmetic.classicWhite,
    SoundController? sound,
    GameTelemetry? telemetry,
    this.onStageCleared,
    this.onCampaignVictory,
    this.onTowerFloorCleared,
    this.onParryLanded,
  }) : sound = sound ?? SoundController(headless: true),
       telemetry = telemetry ?? GameTelemetry(),
       super(
         camera: CameraComponent.withFixedResolution(width: 820, height: 420),
       );

  static const int totalStages = StageConfig.totalStages;
  static const double arenaWidth = 820;
  static const double arenaHeight = 420;
  static const double floorY = 340;
  static const double arenaLeft = 60;
  static const double arenaRight = 760;

  final GameMode mode;
  final Difficulty difficulty;
  final int startStage;
  final List<TechniqueScroll> equippedScrolls;
  final GiCosmetic cosmetic;
  final SoundController sound;
  final GameTelemetry telemetry;
  final void Function(int stage, int kiEarned)? onStageCleared;
  final void Function(int kiEarned)? onCampaignVictory;
  final void Function(int floor, int kiEarned)? onTowerFloorCleared;
  final VoidCallback? onParryLanded;

  late FighterComponent player;
  late FighterComponent enemy;
  StageConfig _stageConfig = StageConfig.forStage(1);
  StagePhase _stagePhase = StagePhase.fighting;

  WarlordHawkComponent? _activeHawk;
  PortcullisGateComponent? _activeGate;
  double _hawkSpawnTimer = 0;

  int currentStage = 1;
  int _sessionKiEarned = 0;
  bool _stageRewardGranted = false;
  bool gameOver = false;
  bool victory = false;

  bool _leftHeld = false;
  bool _rightHeld = false;
  double _enemyAiCooldown = 0.95;
  double _enemyGuardTimer = 0;
  double _enemyPauseTimer = 0;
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
      enemyHealth: 85,
      enemyMaxHealth: 85,
      enemyPosture: 85,
      enemyMaxPosture: 85,
      stance: FighterStance.fighting,
      stage: 1,
      totalStages: totalStages,
      mode: GameMode.campaign,
      stageName: 'CLIFFSIDE GATE',
      enemyName: 'GATE GUARD',
      comboCount: 0,
      sessionKiEarned: 0,
      respectBonus: false,
      isRegenerating: false,
      canBow: true,
      tutorialPrompt: 'STEP 1/4: MOVE CLOSER (◀ / ▶)',
      phasePrompt: null,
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
    _spawnStage(
      mode == GameMode.endlessTower ? 1 : startStage,
      resetPlayerHealth: true,
    );
  }

  void skipTutorial() {
    _tutorialSkipped = true;
    _publishHud();
  }

  String? get _currentTutorialPrompt {
    if (_tutorialSkipped ||
        mode != GameMode.campaign ||
        currentStage != 1 ||
        _stagePhase != StagePhase.fighting ||
        gameOver ||
        victory) {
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

  String? get _currentPhasePrompt {
    if (gameOver || victory) return null;
    if (_stagePhase == StagePhase.advancing) {
      if (_activeGate != null) {
        return 'TIME THE PORTCULLIS GATE — SPRINT RIGHT →';
      }
      return 'STAGE CLEARED — ADVANCE RIGHT →';
    }
    if (_activeHawk != null && !_activeHawk!.resolved) {
      return 'INCOMING HAWK! STRIKE, PARRY OR SWEEP!';
    }
    return null;
  }

  void _advanceTutorial(int completedStep) {
    if (!_tutorialSkipped && _tutorialStep == completedStep) {
      _tutorialStep += 1;
    }
  }

  void restart() {
    gameOver = false;
    victory = false;
    _sessionKiEarned = 0;
    _stageTransitionTimer = 0;
    _hitStopTimer = 0;
    _shakeTimer = 0;
    _spawnStage(
      mode == GameMode.endlessTower ? 1 : startStage,
      resetPlayerHealth: true,
    );
  }

  void _spawnStage(int stage, {required bool resetPlayerHealth}) {
    currentStage = stage;
    _stageConfig = mode == GameMode.endlessTower
        ? StageConfig.forTowerFloor(stage)
        : StageConfig.forStage(stage);
    _stagePhase = StagePhase.fighting;
    _stageRewardGranted = false;
    _activeHawk = null;
    _activeGate = null;
    _stageTransitionTimer = 0;

    final previousHealth = resetPlayerHealth
        ? 100.0
        : (player.health + 25).clamp(0.0, 100.0);

    world.removeAll(world.children.toList());
    world.add(_FortressBackdrop(config: _stageConfig));
    world.add(
      AmbientPetalsComponent(
        arenaWidth: 820,
        arenaHeight: 420,
        stage: _stageConfig.stage,
      ),
    );

    final hasIronPalm = equippedScrolls.contains(TechniqueScroll.ironPalm);
    final hasCraneKick = equippedScrolls.contains(TechniqueScroll.craneKick);
    final hasShadowStep = equippedScrolls.contains(TechniqueScroll.shadowStep);
    final hasDragonSweep = equippedScrolls.contains(
      TechniqueScroll.dragonSweep,
    );

    final isMaster = difficulty == Difficulty.master;
    final baseParry = isMaster ? 0.22 : FighterComponent.parryWindowSeconds;

    player = FighterComponent(
      isPlayer: true,
      giColor: cosmetic.giColor,
      beltColor: cosmetic.beltColor,
      position: Vector2(140, floorY),
      maxHealth: 100,
      maxPosture: 100,
      kickReachBonus: hasCraneKick ? 14 : 0,
      speedMultiplier: hasShadowStep ? 1.18 : 1.0,
      punchDamageMultiplier: hasIronPalm ? 1.2 : 1.0,
      kickDamageMultiplier: hasCraneKick ? 1.15 : 1.0,
      sweepDamageMultiplier: hasDragonSweep ? 1.25 : 1.0,
      postureDamageMultiplier: hasIronPalm ? 1.25 : 1.0,
      sweepPostureRestore: hasDragonSweep ? 10.0 : 0.0,
      parryWindow: hasShadowStep ? baseParry + 0.06 : baseParry,
    )..health = previousHealth;

    enemy = FighterComponent(
      isPlayer: false,
      giColor: _stageConfig.enemyGiColor,
      beltColor: _stageConfig.enemyBeltColor,
      position: Vector2(580, floorY),
      maxHealth: _stageConfig.enemyMaxHealth,
      maxPosture: _stageConfig.enemyMaxPosture,
      reachBonus: _stageConfig.enemyReachBonus,
      speedMultiplier: _stageConfig.enemySpeedMultiplier,
      damageMultiplier:
          _stageConfig.enemyDamageMultiplier * (isMaster ? 1.22 : 1.0),
      hasSpear: _stageConfig.isSpearman,
      isArmored: _stageConfig.isArmored,
      hasConicalHat: _stageConfig.archetype == EnemyArchetype.spearman,
      hasShinobiMask: _stageConfig.archetype == EnemyArchetype.assassin,
      hasWarlordHelm: _stageConfig.archetype == EnemyArchetype.warlord,
    )..facingRight = false;

    world.addAll([player, enemy]);
    _enemyAiCooldown = isMaster ? 0.80 : 1.15;
    _enemyGuardTimer = 0;
    _enemyPauseTimer = 0.6;
    _hawkSpawnTimer = _stageConfig.hasHawkHazard
        ? (stage == totalStages ? 3.8 : 4.8)
        : 0;
    _comboCount = 0;
    _comboResetTimer = 0;
    _hasStruckInStage = false;
    _hasBowedInStage = false;
    _respectBonus = false;
    _cameraZoom = 1.0;
    _targetZoom = 1.0;
    camera.viewfinder.zoom = 1.0;
    camera.viewfinder.position = Vector2(arenaWidth / 2, arenaHeight / 2);
    telemetry.track('stage_start', {
      'mode': mode.name,
      'stage': stage,
      'enemy': _stageConfig.enemyName,
    });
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
    if (gameOver ||
        victory ||
        _stagePhase != StagePhase.fighting ||
        _hasStruckInStage ||
        _hasBowedInStage) {
      return;
    }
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
      sound.play(SfxEvent.bow);
      telemetry.track('bow_respect', {'stage': currentStage});
      HapticFeedback.lightImpact();
    }
    _publishHud();
  }

  void punch() {
    if (gameOver || victory) return;
    if (!player.isBusy && player.isAlive) sound.play(SfxEvent.swoosh, volume: 0.45);
    player.startPunch();
  }

  void kick() {
    if (gameOver || victory) return;
    if (!player.isBusy && player.isAlive) sound.play(SfxEvent.swoosh, volume: 0.55);
    player.startKick();
  }

  void sweep() {
    if (gameOver || victory) return;
    _advanceTutorial(2);
    if (!player.isBusy && player.isAlive) sound.play(SfxEvent.swoosh, volume: 0.5);
    player.startSweep();
  }

  /// Swipe gesture helper for touch screens:
  /// - swipe down: Sweep
  /// - swipe up: Kick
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
    final towardEnemy =
        player.facingRight ? velocity.dx > 180 : velocity.dx < -180;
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

    // Handle enemy defeated -> seamless advance or victory
    if (!enemy.isAlive) {
      if (!_stageRewardGranted) {
        _stageRewardGranted = true;
        if (mode == GameMode.endlessTower) {
          final reward = 30 + (currentStage * 5);
          _sessionKiEarned += reward;
          telemetry.track('tower_floor_clear', {'floor': currentStage});
          onTowerFloorCleared?.call(currentStage, reward);
        } else if (currentStage < totalStages) {
          final reward = 45 + (currentStage * 10);
          _sessionKiEarned += reward;
          telemetry.track('stage_clear', {'stage': currentStage});
          onStageCleared?.call(currentStage, reward);
        } else {
          const reward = 150;
          _sessionKiEarned += reward;
          sound.play(SfxEvent.victory);
          telemetry.track('campaign_victory');
          onCampaignVictory?.call(reward);
        }
      }

      if (mode == GameMode.campaign && currentStage == totalStages) {
        player.moveDirection = (_rightHeld ? 1 : 0) - (_leftHeld ? 1 : 0);
        _clampPositions();
        _stageTransitionTimer += dt;
        if (_stageTransitionTimer >= 1.5) {
          victory = true;
          _publishHud();
        }
        return;
      }

      if (_stagePhase == StagePhase.fighting) {
        _enterAdvancingPhase();
      }
      _updateAdvancingPhase(dt);
      _publishHud();
      return;
    }

    // Player movement
    player.moveDirection = (_rightHeld ? 1 : 0) - (_leftHeld ? 1 : 0);
    player.facingRight = enemy.position.x >= player.position.x;
    enemy.facingRight = player.position.x >= enemy.position.x;

    _emitRunningDust(dt);

    // Classic Karateka health regen when standing back and not engaged
    final dist = (enemy.position.x - player.position.x).abs();
    final canRegen =
        dist > 115 &&
        player.action == FighterAction.idle &&
        player.health < player.maxHealth;
    player.isRegenerating = canRegen;
    if (canRegen) {
      player.health = (player.health + 6 * dt).clamp(0, player.maxHealth);
    }

    // Enemy AI
    _updateEnemyAi(dt, dist);

    // Resolve strikes
    _resolveAttack(attacker: player, defender: enemy);
    _resolveAttack(attacker: enemy, defender: player);

    // Update Warlord's Hawk hazard if enabled for this stage
    _updateHawkHazard(dt);

    _clampPositions();

    if (!player.isAlive) {
      gameOver = true;
      sound.play(SfxEvent.heavyHit);
      telemetry.track('stage_fail', {
        'mode': mode.name,
        'stage': currentStage,
      });
      _triggerHitStop(0.11);
      _triggerShake(9.0, 0.26);
      HapticFeedback.heavyImpact();
    }
    _publishHud();
  }

  void _enterAdvancingPhase() {
    _stagePhase = StagePhase.advancing;
    player.isRegenerating = false;
    _stageTransitionTimer = 0;
    _activeHawk?.removeFromParent();
    _activeHawk = null;

    if (_stageConfig.hasPortcullisAfter) {
      final gateX = math.max(580.0, player.position.x + 150.0).clamp(520.0, 650.0);
      final gate = PortcullisGateComponent(
        gateX: gateX,
        floorY: floorY,
        onSlam: () {
          sound.play(SfxEvent.gateSlam);
          _triggerShake(5.5, 0.16);
          HapticFeedback.mediumImpact();
          world.add(
            SparkBurstComponent(
              origin: Vector2(gateX, floorY - 4),
              primaryColor: const Color(0xFFB5A397),
              secondaryColor: const Color(0xFFF4D35E),
              count: 10,
              speedMin: 40,
              speedMax: 150,
            ),
          );
        },
      );
      _activeGate = gate;
      world.add(gate);
    }
  }

  void _updateAdvancingPhase(double dt) {
    player.moveDirection = (_rightHeld ? 1 : 0) - (_leftHeld ? 1 : 0);
    if (player.moveDirection != 0) {
      player.facingRight = player.moveDirection > 0;
    }
    _emitRunningDust(dt);

    if (_activeGate != null) {
      final crushed = _activeGate!.checkPlayerCollision(player);
      if (crushed) {
        _triggerHitStop(0.10);
        _triggerShake(9.5, 0.24);
        HapticFeedback.heavyImpact();
        _spawnCallout(
          Vector2(player.position.x, floorY - 122),
          'CRUSHED!',
          const Color(0xFFE63946),
        );
        if (!player.isAlive) {
          gameOver = true;
          return;
        }
      }
    } else {
      // Auto-advance fallback after 3.5s on non-gate stages so players never stall
      _stageTransitionTimer += dt;
      if (_stageTransitionTimer >= 3.5) {
        _spawnStage(currentStage + 1, resetPlayerHealth: false);
        return;
      }
    }

    _clampPositions();

    // Reaching the right doorway advances seamlessly to the next fortress stage
    if (player.position.x >= 720) {
      _spawnStage(currentStage + 1, resetPlayerHealth: false);
    }
  }

  void _emitRunningDust(double dt) {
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
  }

  void _updateHawkHazard(double dt) {
    if (!_stageConfig.hasHawkHazard) return;

    if (_activeHawk != null && !_activeHawk!.isMounted) {
      _activeHawk = null;
    }

    if (_activeHawk == null) {
      _hawkSpawnTimer -= dt;
      if (_hawkSpawnTimer <= 0) {
        _hawkSpawnTimer = currentStage == totalStages ? 5.2 : 6.4;
        final fromRight = enemy.position.x >= player.position.x;
        final hawk = WarlordHawkComponent(
          floorY: floorY,
          fromRight: fromRight,
          speed: currentStage == totalStages ? 365 : 330,
        );
        _activeHawk = hawk;
        world.add(hawk);
      }
      return;
    }

    final outcome = _activeHawk!.checkInteraction(player);
    switch (outcome) {
      case HawkOutcome.none:
        break;
      case HawkOutcome.deflected:
        sound.play(SfxEvent.hit);
        telemetry.track('hawk_deflected', {'stage': currentStage});
        _triggerHitStop(0.06);
        _triggerShake(4.5, 0.14);
        HapticFeedback.mediumImpact();
        world.add(
          SparkBurstComponent(
            origin: _activeHawk!.position.clone(),
            primaryColor: const Color(0xFFF4D35E),
            secondaryColor: const Color(0xFFFFFFFF),
            count: 12,
          ),
        );
        _spawnCallout(
          Vector2(player.position.x, floorY - 122),
          'HAWK DEFLECTED!',
          const Color(0xFFF4D35E),
        );
      case HawkOutcome.parried:
        sound.play(SfxEvent.parry);
        telemetry.track('parry_landed', {'source': 'hawk'});
        onParryLanded?.call();
        _triggerHitStop(0.09);
        _triggerShake(6.5, 0.18);
        _targetZoom = 1.06;
        HapticFeedback.heavyImpact();
        world.add(
          ShockwaveComponent(
            position: _activeHawk!.position.clone(),
            color: const Color(0xFFF4D35E),
            maxRadius: 56,
          ),
        );
        _spawnCallout(
          Vector2(player.position.x, floorY - 124),
          'HAWK PARRIED! +8 HP',
          const Color(0xFFF4D35E),
        );
      case HawkOutcome.dodged:
        _spawnCallout(
          Vector2(player.position.x, floorY - 116),
          'DUCKED!',
          const Color(0xFF90E0EF),
        );
      case HawkOutcome.hitPlayer:
        sound.play(SfxEvent.hit);
        _comboCount = 0;
        _triggerHitStop(0.07);
        _triggerShake(6.0, 0.16);
        HapticFeedback.heavyImpact();
        world.add(
          SparkBurstComponent(
            origin: Vector2(player.position.x, floorY - 78),
            primaryColor: const Color(0xFFE63946),
            secondaryColor: const Color(0xFFFFFFFF),
            count: 10,
          ),
        );
        _spawnCallout(
          Vector2(player.position.x, floorY - 122),
          'HAWK STRIKE!',
          const Color(0xFFE63946),
        );
    }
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

    if (_enemyPauseTimer > 0) {
      _enemyPauseTimer -= dt;
      enemy.moveDirection = 0;
      return;
    }

    _enemyAiCooldown -= dt;
    final dirToPlayer = player.position.x < enemy.position.x ? -1.0 : 1.0;

    // Archetype-tuned spacing
    final idealMax = _stageConfig.isSpearman ? 102.0 : 78.0;
    final idealMin = _stageConfig.isSpearman ? 66.0 : 44.0;

    // Raise guard when player telegraphs an attack
    if (player.isInWindup &&
        dist < idealMax + 14 &&
        _enemyAiCooldown <= 0.18 &&
        _rng.nextDouble() < _stageConfig.guardChance) {
      _enemyGuardTimer =
          _stageConfig.archetype == EnemyArchetype.armoredBrute ? 0.56 : 0.42;
      enemy.setGuard(true);
      enemy.moveDirection = 0;
      return;
    }

    if (dist > idealMax) {
      enemy.moveDirection = dirToPlayer;
    } else if (dist < idealMin) {
      enemy.moveDirection = -dirToPlayer;
    } else {
      enemy.moveDirection = 0;
      if (_enemyAiCooldown <= 0) {
        final isMaster = difficulty == Difficulty.master;
        _enemyAiCooldown = _stageConfig.aiCooldownBase * (isMaster ? 0.78 : 1.0);
        // Brief breathing-room pause after striking so players can step back & regen
        _enemyPauseTimer = isMaster ? 0.22 : 0.55;
        final roll = _rng.nextDouble();
        if ((player.action == FighterAction.guard ||
                roll < _stageConfig.sweepChance) &&
            dist <= 72 + _stageConfig.enemyReachBonus) {
          enemy.startSweep();
        } else if (dist > 60 + _stageConfig.enemyReachBonus * 0.5) {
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
      defender.damageMultiplier *= 1.25;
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
      postureDamageMultiplier: attacker.postureDamageMultiplier,
    );

    if (attacker.action == FighterAction.sweep &&
        attacker.sweepPostureRestore > 0 &&
        (outcome == HitOutcome.hit || outcome == HitOutcome.counterHit)) {
      attacker.posture = (attacker.posture + attacker.sweepPostureRestore)
          .clamp(0, attacker.maxPosture);
    }

    switch (outcome) {
      case HitOutcome.parried:
        attacker.onAttackParried(knockbackDir: -knockbackDir);
        sound.play(SfxEvent.parry);
        if (defender.isPlayer) {
          telemetry.track('parry_landed', {'stage': currentStage});
          onParryLanded?.call();
        }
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
          defender.isPlayer ? 'PARRY! +8 HP' : 'PARRY!',
          const Color(0xFFF4D35E),
        );

      case HitOutcome.guardBroken:
        sound.play(SfxEvent.guardBreak);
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
        sound.play(SfxEvent.block, volume: 0.7);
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
        sound.play(SfxEvent.heavyHit);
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
        sound.play(isHeavy || !defender.isAlive ? SfxEvent.heavyHit : SfxEvent.hit);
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
    world.add(
      FloatingCalloutComponent(position: pos, text: text, color: color),
    );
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
      mode: mode,
      stageName: _stageConfig.stageName,
      enemyName: _stageConfig.enemyName,
      comboCount: _comboCount,
      sessionKiEarned: _sessionKiEarned,
      respectBonus: _respectBonus,
      isRegenerating: player.isRegenerating,
      canBow:
          _stagePhase == StagePhase.fighting &&
          !_hasStruckInStage &&
          !_hasBowedInStage &&
          !gameOver &&
          !victory,
      tutorialPrompt: _currentTutorialPrompt,
      phasePrompt: _currentPhasePrompt,
      gameOver: gameOver,
      victory: victory,
    );
  }
}

class _FortressBackdrop extends PositionComponent {
  _FortressBackdrop({required this.config})
    : super(position: Vector2.zero(), size: Vector2(820, 420), priority: -10);

  final StageConfig config;

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final wallPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: config.skyColors,
      ).createShader(Rect.fromLTWH(0, 0, size.x, KurokazeGame.floorY));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, KurokazeGame.floorY), wallPaint);

    // Moon / celestial glow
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

    // Stage-distinct architectural motifs
    switch (config.stage) {
      case 1:
        // Cliffside Torii Gate silhouette
        final toriiPaint = Paint()..color = const Color(0xFF4A1922);
        canvas.drawRect(const Rect.fromLTWH(340, 120, 18, 220), toriiPaint);
        canvas.drawRect(const Rect.fromLTWH(462, 120, 18, 220), toriiPaint);
        canvas.drawRect(const Rect.fromLTWH(310, 114, 200, 16), toriiPaint);
        canvas.drawRect(const Rect.fromLTWH(328, 148, 164, 11), toriiPaint);
      case 2:
        // Bamboo Courtyard stalks
        final bambooPaint = Paint()..color = const Color(0xFF153029);
        for (double x = 40; x < size.x; x += 68) {
          canvas.drawRect(
            Rect.fromLTWH(x, 0, 10, KurokazeGame.floorY),
            bambooPaint,
          );
          for (double y = 50; y < KurokazeGame.floorY; y += 54) {
            canvas.drawLine(
              Offset(x, y),
              Offset(x + 10, y),
              Paint()
                ..color = const Color(0xFF2D6A4F)
                ..strokeWidth = 2,
            );
          }
        }
      case 3:
        // Lantern Dojo rafters & glowing hanging lanterns
        final pillarPaint = Paint()..color = const Color(0xFF150E1B);
        for (double x = 80; x < size.x; x += 180) {
          canvas.drawRect(
            Rect.fromLTWH(x, 0, 16, KurokazeGame.floorY),
            pillarPaint,
          );
        }
        for (double x = 170; x < size.x; x += 180) {
          canvas.drawLine(
            Offset(x, 14),
            Offset(x, 62),
            Paint()
              ..color = Colors.white24
              ..strokeWidth = 1.5,
          );
          canvas.drawCircle(
            Offset(x, 76),
            28,
            Paint()..color = const Color(0xFFF4A261).withValues(alpha: 0.18),
          );
          canvas.drawOval(
            Rect.fromCenter(center: Offset(x, 76), width: 22, height: 28),
            Paint()..color = const Color(0xFFF4A261).withValues(alpha: 0.85),
          );
        }
      case 4:
        // Watchtower stone crenellations
        final stonePaint = Paint()..color = const Color(0xFF1A202C);
        canvas.drawRect(
          Rect.fromLTWH(0, KurokazeGame.floorY - 76, size.x, 76),
          stonePaint,
        );
        for (double x = 0; x < size.x; x += 72) {
          canvas.drawRect(
            Rect.fromLTWH(x, KurokazeGame.floorY - 104, 40, 28),
            stonePaint,
          );
        }
      default:
        // Throne Room banners & braziers
        final pillarPaint = Paint()..color = const Color(0xFF190A12);
        for (double x = 70; x < size.x; x += 170) {
          canvas.drawRect(
            Rect.fromLTWH(x, 0, 20, KurokazeGame.floorY),
            pillarPaint,
          );
        }
        final bannerPaint = Paint()..color = const Color(0xFF780000);
        final crestPaint = Paint()..color = const Color(0xFFFFB703);
        for (double x = 145; x < size.x - 100; x += 170) {
          canvas.drawRect(Rect.fromLTWH(x, 14, 34, 150), bannerPaint);
          canvas.drawCircle(Offset(x + 17, 74), 9, crestPaint);
        }
    }

    // Top fortress beam
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.x, 14),
      Paint()..color = const Color(0xFF150E1B),
    );

    // Floor
    canvas.drawRect(
      Rect.fromLTWH(
        0,
        KurokazeGame.floorY,
        size.x,
        size.y - KurokazeGame.floorY,
      ),
      Paint()..color = config.floorColor,
    );
    canvas.drawLine(
      const Offset(0, KurokazeGame.floorY),
      Offset(size.x, KurokazeGame.floorY),
      Paint()
        ..color = config.accentColor
        ..strokeWidth = 3,
    );
  }
}

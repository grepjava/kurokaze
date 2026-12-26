import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'fighter.dart';

class KurokazeHudState {
  const KurokazeHudState({
    required this.playerHealth,
    required this.playerMaxHealth,
    required this.enemyHealth,
    required this.enemyMaxHealth,
    required this.stance,
    required this.stage,
    required this.totalStages,
    required this.gameOver,
    required this.victory,
  });

  final double playerHealth;
  final double playerMaxHealth;
  final double enemyHealth;
  final double enemyMaxHealth;
  final FighterStance stance;
  final int stage;
  final int totalStages;
  final bool gameOver;
  final bool victory;
}

class KurokazeGame extends FlameGame with KeyboardEvents {
  static const int totalStages = 3;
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
  double _enemyAiCooldown = 0.6;
  double _stageTransitionTimer = 0;

  final ValueNotifier<KurokazeHudState> hudState = ValueNotifier(
    const KurokazeHudState(
      playerHealth: 100,
      playerMaxHealth: 100,
      enemyHealth: 100,
      enemyMaxHealth: 100,
      stance: FighterStance.fighting,
      stage: 1,
      totalStages: totalStages,
      gameOver: false,
      victory: false,
    ),
  );

  @override
  Color backgroundColor() => const Color(0xFF14111D);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    camera.viewfinder.anchor = Anchor.topLeft;
    _spawnStage(1, resetPlayerHealth: true);
  }

  void restart() {
    gameOver = false;
    victory = false;
    _stageTransitionTimer = 0;
    _spawnStage(1, resetPlayerHealth: true);
  }

  void _spawnStage(int stage, {required bool resetPlayerHealth}) {
    currentStage = stage;
    final previousHealth = resetPlayerHealth ? 100.0 : player.health;

    world.removeAll(world.children.toList());
    world.add(_FortressBackdrop(stage: stage));

    player = FighterComponent(
      isPlayer: true,
      giColor: const Color(0xFFF3EFE6),
      beltColor: const Color(0xFFD62828),
      position: Vector2(180, floorY),
      maxHealth: 100,
    )..health = previousHealth;

    final isBoss = stage == totalStages;
    enemy = FighterComponent(
      isPlayer: false,
      giColor: isBoss ? const Color(0xFF2B1B2E) : const Color(0xFF2E3A59),
      beltColor: isBoss ? const Color(0xFFFFB703) : const Color(0xFF9E2A2B),
      position: Vector2(580, floorY),
      maxHealth: isBoss ? 140 : 80 + (stage - 1) * 20,
    )..facingRight = false;

    world.addAll([player, enemy]);
    _enemyAiCooldown = 0.7;
    _publishHud();
  }

  void setMoveLeft(bool held) => _leftHeld = held;
  void setMoveRight(bool held) => _rightHeld = held;

  void toggleStance() {
    if (gameOver || victory) return;
    player.toggleStance();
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
    super.update(dt);

    if (gameOver || victory) return;

    if (!enemy.isAlive) {
      player.moveDirection = (_rightHeld ? 1 : 0) - (_leftHeld ? 1 : 0);
      _clampPositions();
      _stageTransitionTimer += dt;
      if (_stageTransitionTimer >= 1.4) {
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

    // Classic Karateka health regen when standing back and not engaged
    final dist = (enemy.position.x - player.position.x).abs();
    if (dist > 140 &&
        player.action == FighterAction.idle &&
        player.health < player.maxHealth) {
      player.health = (player.health + 4 * dt).clamp(0, player.maxHealth);
    }

    // Simple enemy AI
    _updateEnemyAi(dt, dist);

    // Resolve strikes
    _resolveAttack(attacker: player, defender: enemy);
    _resolveAttack(attacker: enemy, defender: player);

    _clampPositions();

    if (!player.isAlive) {
      gameOver = true;
    }
    _publishHud();
  }

  void _updateEnemyAi(double dt, double dist) {
    if (enemy.isBusy || !enemy.isAlive) {
      enemy.moveDirection = 0;
      return;
    }

    _enemyAiCooldown -= dt;
    final dirToPlayer = player.position.x < enemy.position.x ? -1.0 : 1.0;

    if (dist > 74) {
      enemy.moveDirection = dirToPlayer;
    } else if (dist < 44) {
      enemy.moveDirection = -dirToPlayer;
    } else {
      enemy.moveDirection = 0;
      if (_enemyAiCooldown <= 0) {
        final aggression = 0.55 - (currentStage - 1) * 0.1;
        _enemyAiCooldown = math.max(0.28, aggression);
        if (dist > 58) {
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
    if (dist <= attacker.attackReach) {
      attacker.hasLandedHitThisSwing = true;
      final knockbackDir = attacker.facingRight ? 1.0 : -1.0;
      defender.takeHit(attacker.attackDamage, knockbackDir: knockbackDir);
    }
  }

  void _clampPositions() {
    player.position.x = player.position.x.clamp(arenaLeft, arenaRight);
    enemy.position.x = enemy.position.x.clamp(arenaLeft, arenaRight);

    // Prevent fighters from overlapping too tightly while both alive
    if (player.isAlive && enemy.isAlive) {
      final minSep = 38.0;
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
      enemyHealth: enemy.health,
      enemyMaxHealth: enemy.maxHealth,
      stance: player.stance,
      stage: currentStage,
      totalStages: totalStages,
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

    // Sky / interior wall gradient
    final wallPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1F162D), Color(0xFF3A1F3D), Color(0xFF221626)],
      ).createShader(Rect.fromLTWH(0, 0, size.x, KurokazeGame.floorY));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, KurokazeGame.floorY), wallPaint);

    // Moon / lantern window
    canvas.drawCircle(
      Offset(660, 92),
      34,
      Paint()..color = const Color(0xFFF4D35E).withValues(alpha: 0.85),
    );

    // Shoji pillars
    final pillarPaint = Paint()..color = const Color(0xFF150E1B);
    for (double x = 80; x < size.x; x += 180) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 18, KurokazeGame.floorY), pillarPaint);
    }

    // Tatami / stone floor
    canvas.drawRect(
      Rect.fromLTWH(0, KurokazeGame.floorY, size.x, size.y - KurokazeGame.floorY),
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

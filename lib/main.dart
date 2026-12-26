import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/fighter.dart';
import 'game/kurokaze_game.dart';
import 'game/progression.dart';
import 'game/sound_controller.dart';
import 'game/telemetry.dart';
import 'ui/dojo_hub.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  final store = await ProgressStore.load();
  runApp(KurokazeApp(store: store));
}

class KurokazeApp extends StatefulWidget {
  const KurokazeApp({super.key, this.store, this.startInArena = false});

  final ProgressStore? store;
  final bool startInArena;

  @override
  State<KurokazeApp> createState() => _KurokazeAppState();
}

class _KurokazeAppState extends State<KurokazeApp> {
  late final ProgressStore _store;
  bool _inArena = false;
  GameMode _activeMode = GameMode.campaign;
  int _activeStartStage = 1;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? ProgressStore();
    _inArena = widget.startInArena;
  }

  void _launchCampaign(int startStage) {
    setState(() {
      _activeMode = GameMode.campaign;
      _activeStartStage = startStage;
      _inArena = true;
    });
  }

  void _launchTower() {
    setState(() {
      _activeMode = GameMode.endlessTower;
      _activeStartStage = 1;
      _inArena = true;
    });
  }

  void _returnToHub() {
    setState(() {
      _inArena = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kurokaze',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: _inArena
          ? KurokazeScreen(
              store: _store,
              mode: _activeMode,
              startStage: _activeStartStage,
              onExitToHub: _returnToHub,
            )
          : DojoHubScreen(
              store: _store,
              onStartCampaign: _launchCampaign,
              onStartEndlessTower: _launchTower,
            ),
    );
  }
}

class KurokazeScreen extends StatefulWidget {
  const KurokazeScreen({
    super.key,
    required this.store,
    this.mode = GameMode.campaign,
    this.startStage = 1,
    this.onExitToHub,
  });

  final ProgressStore store;
  final GameMode mode;
  final int startStage;
  final VoidCallback? onExitToHub;

  @override
  State<KurokazeScreen> createState() => _KurokazeScreenState();
}

class _KurokazeScreenState extends State<KurokazeScreen> {
  late final KurokazeGame _game;
  late final SoundController _sound;
  final GameTelemetry _telemetry = GameTelemetry();

  @override
  void initState() {
    super.initState();
    final progress = widget.store.progress;
    _sound = SoundController(enabled: progress.soundEnabled);
    _game = KurokazeGame(
      mode: widget.mode,
      difficulty: progress.difficulty,
      startStage: widget.startStage,
      equippedScrolls: progress.equippedScrolls,
      cosmetic: progress.equippedCosmetic,
      sound: _sound,
      telemetry: _telemetry,
      onStageCleared: (stage, ki) =>
          widget.store.recordCampaignStageCleared(stage, kiReward: ki),
      onCampaignVictory: (ki) =>
          widget.store.recordCampaignVictory(kiReward: ki),
      onTowerFloorCleared: (floor, ki) =>
          widget.store.recordTowerFloorCleared(floor, kiReward: ki),
      onParryLanded: () => widget.store.recordParry(),
    );
  }

  @override
  void dispose() {
    _sound.dispose();
    super.dispose();
  }

  void _toggleSound() {
    widget.store.toggleSound();
    setState(() {
      _sound.setEnabled(widget.store.progress.soundEnabled);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0A14),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Full-bleed responsive Flame viewport + swipe gesture layer
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanEnd: (details) =>
                _game.handleArenaSwipe(details.velocity.pixelsPerSecond),
            child: GameWidget(game: _game),
          ),
          // Floating translucent HUD & ergonomic 2-thumb mobile controls
          SafeArea(
            child: Column(
              children: [
                _TopHud(
                  game: _game,
                  soundEnabled: widget.store.progress.soundEnabled,
                  onToggleSound: _toggleSound,
                  onExitToHub: widget.onExitToHub,
                ),
                _PhaseBanner(game: _game),
                _TutorialBanner(game: _game),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [_CombatBadges(game: _game)],
                  ),
                ),
                _ControlsOverlay(game: _game),
              ],
            ),
          ),
          _EndOverlay(game: _game, onExitToHub: widget.onExitToHub),
        ],
      ),
    );
  }
}

class _TopHud extends StatelessWidget {
  const _TopHud({
    required this.game,
    required this.soundEnabled,
    required this.onToggleSound,
    this.onExitToHub,
  });

  final KurokazeGame game;
  final bool soundEnabled;
  final VoidCallback onToggleSound;
  final VoidCallback? onExitToHub;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KurokazeHudState>(
      valueListenable: game.hudState,
      builder: (context, state, _) {
        final headerText = state.mode == GameMode.endlessTower
            ? state.stageName
            : 'STAGE ${state.stage}/${state.totalStages} • ${state.stageName}';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.72),
                Colors.transparent,
              ],
            ),
          ),
          child: Row(
            children: [
              if (onExitToHub != null) ...[
                GestureDetector(
                  onTap: onExitToHub,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Text(
                      'DOJO',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              GestureDetector(
                onTap: onToggleSound,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: soundEnabled
                          ? const Color(0xFFF4D35E).withValues(alpha: 0.5)
                          : Colors.white24,
                    ),
                  ),
                  child: Text(
                    soundEnabled ? 'SFX' : 'MUTE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: soundEnabled
                          ? const Color(0xFFF4D35E)
                          : Colors.white38,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _FighterVitals(
                  label: state.isRegenerating
                      ? 'KUROKAZE • +HP'
                      : (state.respectBonus ? 'KUROKAZE • +KI' : 'KUROKAZE'),
                  healthValue: state.playerHealth / state.playerMaxHealth,
                  postureValue: state.playerPosture / state.playerMaxPosture,
                  healthColor: state.isRegenerating
                      ? const Color(0xFF52B788)
                      : const Color(0xFFE63946),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    Text(
                      headerText,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: Color(0xFFF4D35E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.stance == FighterStance.fighting
                          ? 'FIGHT STANCE'
                          : 'RUN STANCE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: state.stance == FighterStance.fighting
                            ? Colors.white70
                            : const Color(0xFFFF9F1C),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _FighterVitals(
                  label: state.enemyName,
                  healthValue: state.enemyHealth / state.enemyMaxHealth,
                  postureValue: state.enemyPosture / state.enemyMaxPosture,
                  healthColor: const Color(0xFF4CC9F0),
                  alignRight: true,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PhaseBanner extends StatelessWidget {
  const _PhaseBanner({required this.game});

  final KurokazeGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KurokazeHudState>(
      valueListenable: game.hudState,
      builder: (context, state, _) {
        final prompt = state.phasePrompt;
        if (prompt == null) return const SizedBox.shrink();
        final isDanger =
            prompt.contains('HAWK') || prompt.contains('PORTCULLIS');
        final accent = isDanger
            ? const Color(0xFFE63946)
            : const Color(0xFF52B788);
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: 0.85)),
            ),
            child: Text(
              prompt,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: accent,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TutorialBanner extends StatelessWidget {
  const _TutorialBanner({required this.game});

  final KurokazeGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KurokazeHudState>(
      valueListenable: game.hudState,
      builder: (context, state, _) {
        final prompt = state.tutorialPrompt;
        if (prompt == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFF4D35E).withValues(alpha: 0.55),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  prompt,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: Color(0xFFF4D35E),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: game.skipTutorial,
                  child: const Text(
                    'SKIP',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white54,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FighterVitals extends StatelessWidget {
  const _FighterVitals({
    required this.label,
    required this.healthValue,
    required this.postureValue,
    required this.healthColor,
    this.alignRight = false,
  });

  final String label;
  final double healthValue;
  final double postureValue;
  final Color healthColor;
  final bool alignRight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignRight
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: healthValue.clamp(0, 1),
            minHeight: 11,
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation<Color>(healthColor),
          ),
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: postureValue.clamp(0, 1),
            minHeight: 4,
            backgroundColor: Colors.white10,
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFF4D35E)),
          ),
        ),
      ],
    );
  }
}

class _CombatBadges extends StatelessWidget {
  const _CombatBadges({required this.game});

  final KurokazeGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KurokazeHudState>(
      valueListenable: game.hudState,
      builder: (context, state, _) {
        if (state.comboCount < 2) return const SizedBox.shrink();
        return Positioned(
          top: 8,
          left: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: const Color(0xFFF4D35E).withValues(alpha: 0.7),
              ),
            ),
            child: Text(
              '${state.comboCount} HIT COMBO',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                color: Color(0xFFF4D35E),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EndOverlay extends StatelessWidget {
  const _EndOverlay({required this.game, this.onExitToHub});

  final KurokazeGame game;
  final VoidCallback? onExitToHub;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KurokazeHudState>(
      valueListenable: game.hudState,
      builder: (context, state, _) {
        if (!state.gameOver && !state.victory) {
          return const SizedBox.shrink();
        }
        return Container(
          color: Colors.black.withValues(alpha: 0.78),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.victory ? 'FORTRESS CLEARED' : 'DEFEATED',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3,
                  color: state.victory
                      ? const Color(0xFFF4D35E)
                      : const Color(0xFFE63946),
                ),
              ),
              if (state.sessionKiEarned > 0) ...[
                const SizedBox(height: 8),
                Text(
                  '+${state.sessionKiEarned} KI EARNED',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: Color(0xFFF4D35E),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton(
                    onPressed: game.restart,
                    child: const Text('PLAY AGAIN'),
                  ),
                  if (onExitToHub != null) ...[
                    const SizedBox(width: 12),
                    OutlinedButton(
                      onPressed: onExitToHub,
                      child: const Text('DOJO HUB'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ControlsOverlay extends StatelessWidget {
  const _ControlsOverlay({required this.game});

  final KurokazeGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KurokazeHudState>(
      valueListenable: game.hudState,
      builder: (context, state, _) {
        final compact = MediaQuery.sizeOf(context).width < 640;
        return Container(
          padding: EdgeInsets.fromLTRB(
            compact ? 10 : 18,
            6,
            compact ? 10 : 18,
            10,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                Colors.black.withValues(alpha: 0.65),
                Colors.transparent,
              ],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Left-thumb cluster: movement + parry/guard
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _HoldButton(
                        label: '◀',
                        width: compact ? 52 : 58,
                        height: compact ? 52 : 48,
                        onChanged: game.setMoveLeft,
                      ),
                      const SizedBox(width: 8),
                      _HoldButton(
                        label: '▶',
                        width: compact ? 52 : 58,
                        height: compact ? 52 : 48,
                        onChanged: game.setMoveRight,
                      ),
                      const SizedBox(width: 8),
                      _HoldButton(
                        label: 'PARRY',
                        width: compact ? 66 : 74,
                        height: compact ? 52 : 48,
                        fontSize: 12,
                        accent: const Color(0xFFF4D35E),
                        onChanged: game.setGuard,
                      ),
                    ],
                  ),
                  // Right-thumb cluster: stance/bow + strikes
                  Flexible(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        if (state.canBow)
                          _ActionPill(
                            label: 'BOW',
                            accent: const Color(0xFFF4D35E),
                            onTap: game.bow,
                          ),
                        _ActionPill(
                          label: 'STANCE',
                          accent: state.stance == FighterStance.running
                              ? const Color(0xFFFF9F1C)
                              : Colors.white70,
                          onTap: game.toggleStance,
                        ),
                        _ActionPill(
                          label: 'PUNCH',
                          filled: true,
                          accent: const Color(0xFFE63946),
                          onTap: game.punch,
                        ),
                        _ActionPill(
                          label: 'KICK',
                          filled: true,
                          accent: const Color(0xFF4CC9F0),
                          onTap: game.kick,
                        ),
                        _ActionPill(
                          label: 'SWEEP',
                          filled: true,
                          accent: const Color(0xFFFF9F1C),
                          onTap: game.sweep,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!compact) ...[
                const SizedBox(height: 5),
                const Text(
                  'Swipe arena: ↓ sweep • ↑ kick • → sprint/flying kick • ← parry  |  Keys: A/D • S/Shift • Space • J/K/L • B',
                  style: TextStyle(fontSize: 10.5, color: Colors.white54),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.label,
    required this.onTap,
    required this.accent,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final Color accent;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onTap(),
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled
              ? accent.withValues(alpha: 0.28)
              : Colors.black.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: accent.withValues(alpha: 0.7)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: filled ? Colors.white : accent,
          ),
        ),
      ),
    );
  }
}

class _HoldButton extends StatelessWidget {
  const _HoldButton({
    required this.label,
    required this.onChanged,
    this.width = 56,
    this.height = 48,
    this.fontSize = 18,
    this.accent,
  });

  final String label;
  final ValueChanged<bool> onChanged;
  final double width;
  final double height;
  final double fontSize;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onChanged(true),
      onTapUp: (_) => onChanged(false),
      onTapCancel: () => onChanged(false),
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: (accent ?? Colors.white).withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: (accent ?? Colors.white).withValues(alpha: 0.45),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.bold,
            color: accent ?? Colors.white,
          ),
        ),
      ),
    );
  }
}

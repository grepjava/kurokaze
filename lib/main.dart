import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import 'game/fighter.dart';
import 'game/kurokaze_game.dart';

void main() {
  runApp(const KurokazeApp());
}

class KurokazeApp extends StatelessWidget {
  const KurokazeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kurokaze',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const KurokazeScreen(),
    );
  }
}

class KurokazeScreen extends StatefulWidget {
  const KurokazeScreen({super.key});

  @override
  State<KurokazeScreen> createState() => _KurokazeScreenState();
}

class _KurokazeScreenState extends State<KurokazeScreen> {
  late final KurokazeGame _game;

  @override
  void initState() {
    super.initState();
    _game = KurokazeGame();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0A14),
      body: SafeArea(
        child: Column(
          children: [
            _TopHud(game: _game),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 820 / 420,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: GameWidget(game: _game),
                      ),
                      _CombatBadges(game: _game),
                      _EndOverlay(game: _game),
                    ],
                  ),
                ),
              ),
            ),
            _ControlsBar(game: _game),
          ],
        ),
      ),
    );
  }
}

class _TopHud extends StatelessWidget {
  const _TopHud({required this.game});

  final KurokazeGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KurokazeHudState>(
      valueListenable: game.hudState,
      builder: (context, state, _) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: _FighterVitals(
                  label: state.respectBonus ? 'KUROKAZE • +KI' : 'KUROKAZE',
                  healthValue: state.playerHealth / state.playerMaxHealth,
                  postureValue: state.playerPosture / state.playerMaxPosture,
                  healthColor: const Color(0xFFE63946),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    Text(
                      'STAGE ${state.stage}/${state.totalStages}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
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
                  label: state.stage == state.totalStages ? 'WARLORD' : 'GUARD',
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
          top: 12,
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
  const _EndOverlay({required this.game});

  final KurokazeGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KurokazeHudState>(
      valueListenable: game.hudState,
      builder: (context, state, _) {
        if (!state.gameOver && !state.victory) {
          return const SizedBox.shrink();
        }
        return Container(
          color: Colors.black.withValues(alpha: 0.72),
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
              const SizedBox(height: 16),
              FilledButton(
                onPressed: game.restart,
                child: const Text('PLAY AGAIN'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ControlsBar extends StatelessWidget {
  const _ControlsBar({required this.game});

  final KurokazeGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KurokazeHudState>(
      valueListenable: game.hudState,
      builder: (context, state, _) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Column(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _HoldButton(label: '◀', onChanged: game.setMoveLeft),
                      const SizedBox(width: 8),
                      _HoldButton(label: '▶', onChanged: game.setMoveRight),
                      const SizedBox(width: 8),
                      _HoldButton(
                        label: 'PARRY',
                        width: 74,
                        fontSize: 12,
                        accent: const Color(0xFFF4D35E),
                        onChanged: game.setGuard,
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (state.canBow) ...[
                        OutlinedButton(
                          onPressed: game.bow,
                          child: const Text('BOW'),
                        ),
                        const SizedBox(width: 8),
                      ],
                      OutlinedButton(
                        onPressed: game.toggleStance,
                        child: const Text('STANCE'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: game.punch,
                        child: const Text('PUNCH'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: game.kick,
                        child: const Text('KICK'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: game.sweep,
                        child: const Text('SWEEP'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'A/D move • S/Shift guard/parry • Space stance • J/Z punch • K/X kick • L/C sweep • B bow',
                style: TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HoldButton extends StatelessWidget {
  const _HoldButton({
    required this.label,
    required this.onChanged,
    this.width = 56,
    this.fontSize = 18,
    this.accent,
  });

  final String label;
  final ValueChanged<bool> onChanged;
  final double width;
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
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: (accent ?? Colors.white).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: (accent ?? Colors.white).withValues(alpha: 0.35),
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

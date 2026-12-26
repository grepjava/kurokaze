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
                child: _HealthBar(
                  label: 'KUROKAZE',
                  value: state.playerHealth / state.playerMaxHealth,
                  color: const Color(0xFFE63946),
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
                child: _HealthBar(
                  label: state.stage == state.totalStages ? 'WARLORD' : 'GUARD',
                  value: state.enemyHealth / state.enemyMaxHealth,
                  color: const Color(0xFF4CC9F0),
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

class _HealthBar extends StatelessWidget {
  const _HealthBar({
    required this.label,
    required this.value,
    required this.color,
    this.alignRight = false,
  });

  final String label;
  final double value;
  final Color color;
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
            value: value.clamp(0, 1),
            minHeight: 12,
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _HoldButton(
                    label: '◀',
                    onChanged: game.setMoveLeft,
                  ),
                  const SizedBox(width: 10),
                  _HoldButton(
                    label: '▶',
                    onChanged: game.setMoveRight,
                  ),
                ],
              ),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: game.toggleStance,
                    child: const Text('STANCE'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: game.punch,
                    child: const Text('PUNCH'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.tonal(
                    onPressed: game.kick,
                    child: const Text('KICK'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Keyboard: A/D or ◀/▶ move • Space stance • J/Z punch • K/X kick',
            style: TextStyle(fontSize: 11, color: Colors.white54),
          ),
        ],
      ),
    );
  }
}

class _HoldButton extends StatelessWidget {
  const _HoldButton({required this.label, required this.onChanged});

  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onChanged(true),
      onTapUp: (_) => onChanged(false),
      onTapCancel: () => onChanged(false),
      child: Container(
        width: 56,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white12,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white24),
        ),
        child: Text(label, style: const TextStyle(fontSize: 18)),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../game/progression.dart';
import '../game/stage_config.dart';

class DojoHubScreen extends StatelessWidget {
  const DojoHubScreen({
    super.key,
    required this.store,
    required this.onStartCampaign,
    required this.onStartEndlessTower,
  });

  final ProgressStore store;
  final ValueChanged<int> onStartCampaign;
  final VoidCallback onStartEndlessTower;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0A14),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1F162D), Color(0xFF120C1C), Color(0xFF0D0A14)],
          ),
        ),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final progress = store.progress;
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _HubHeader(store: store, progress: progress),
                        const SizedBox(height: 16),
                        _CampaignCard(
                          progress: progress,
                          onStartCampaign: onStartCampaign,
                        ),
                        const SizedBox(height: 12),
                        _EndlessTowerCard(
                          progress: progress,
                          onStart: onStartEndlessTower,
                        ),
                        const SizedBox(height: 16),
                        _ScrollsSection(store: store, progress: progress),
                        const SizedBox(height: 16),
                        _CosmeticsSection(store: store, progress: progress),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HubHeader extends StatelessWidget {
  const _HubHeader({required this.store, required this.progress});

  final ProgressStore store;
  final PlayerProgress progress;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'KUROKAZE',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: 4,
                color: Color(0xFFF4D35E),
              ),
            ),
            Text(
              'SHADOW OF THE FORTRESS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
                color: Colors.white60,
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _StatChip(
              label: 'KI',
              value: '${progress.kiCoins}',
              accent: const Color(0xFFF4D35E),
            ),
            _StatChip(
              label: 'CLEARS',
              value: '${progress.fortressClears}',
              accent: const Color(0xFFE63946),
            ),
            _StatChip(
              label: 'TOWER',
              value: 'F${progress.bestTowerFloor}',
              accent: const Color(0xFF4CC9F0),
            ),
            _StatChip(
              label: 'PARRIES',
              value: '${progress.totalParries}',
              accent: const Color(0xFF52B788),
            ),
            GestureDetector(
              onTap: store.toggleDifficulty,
              child: _StatChip(
                label: 'DIFF',
                value: progress.difficulty == Difficulty.master
                    ? 'MASTER'
                    : 'NORMAL',
                accent: progress.difficulty == Difficulty.master
                    ? const Color(0xFFE63946)
                    : const Color(0xFF52B788),
              ),
            ),
            GestureDetector(
              onTap: store.toggleSound,
              child: _StatChip(
                label: 'SFX',
                value: progress.soundEnabled ? 'ON' : 'OFF',
                accent: progress.soundEnabled
                    ? const Color(0xFFF4D35E)
                    : Colors.white38,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label ',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.white60,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({
    required this.progress,
    required this.onStartCampaign,
  });

  final PlayerProgress progress;
  final ValueChanged<int> onStartCampaign;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFE63946).withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'FORTRESS CAMPAIGN',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '5 Chapters • Select any unlocked stage',
                    style: TextStyle(fontSize: 11, color: Colors.white60),
                  ),
                ],
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE63946),
                ),
                onPressed: () =>
                    onStartCampaign(progress.highestUnlockedStage),
                child: const Text(
                  'FIGHT',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(StageConfig.totalStages, (index) {
              final stageNum = index + 1;
              final cfg = StageConfig.forStage(stageNum);
              final unlocked = stageNum <= progress.highestUnlockedStage;
              return GestureDetector(
                onTap: unlocked ? () => onStartCampaign(stageNum) : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: unlocked
                        ? cfg.accentColor.withValues(alpha: 0.2)
                        : Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: unlocked
                          ? cfg.accentColor.withValues(alpha: 0.75)
                          : Colors.white12,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        unlocked ? 'CH $stageNum • ${cfg.stageName}' : 'CH $stageNum • LOCKED',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: unlocked ? Colors.white : Colors.white38,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        cfg.enemyName,
                        style: TextStyle(
                          fontSize: 10,
                          color: unlocked ? Colors.white70 : Colors.white24,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _EndlessTowerCard extends StatelessWidget {
  const _EndlessTowerCard({required this.progress, required this.onStart});

  final PlayerProgress progress;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF4CC9F0).withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ENDLESS TOWER',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    color: Color(0xFF4CC9F0),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Infinite scaling gauntlet • Best Floor: ${progress.bestTowerFloor}',
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ],
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF4CC9F0),
              foregroundColor: const Color(0xFF0D0A14),
            ),
            onPressed: onStart,
            child: const Text(
              'CLIMB',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScrollsSection extends StatelessWidget {
  const _ScrollsSection({required this.store, required this.progress});

  final ProgressStore store;
  final PlayerProgress progress;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'TECHNIQUE SCROLLS (${progress.equippedScrolls.length}/${PlayerProgress.maxEquippedScrolls} EQUIPPED)',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.4,
            color: Color(0xFFF4D35E),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: TechniqueScroll.values.map((scroll) {
            final unlocked = progress.unlockedScrolls.contains(scroll);
            final equipped = progress.equippedScrolls.contains(scroll);
            final canAfford = progress.kiCoins >= scroll.cost;
            return GestureDetector(
              onTap: () {
                if (unlocked) {
                  store.toggleEquipScroll(scroll);
                } else if (canAfford) {
                  store.unlockScroll(scroll);
                }
              },
              child: Container(
                width: 215,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: equipped
                      ? const Color(0xFFF4D35E).withValues(alpha: 0.16)
                      : Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: equipped
                        ? const Color(0xFFF4D35E)
                        : (unlocked ? Colors.white24 : Colors.white12),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            scroll.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: unlocked ? Colors.white : Colors.white54,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          equipped
                              ? 'ON'
                              : (unlocked ? 'EQUIP' : '${scroll.cost} KI'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: equipped
                                ? const Color(0xFFF4D35E)
                                : (canAfford || unlocked
                                      ? Colors.white70
                                      : Colors.white38),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      scroll.description,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _CosmeticsSection extends StatelessWidget {
  const _CosmeticsSection({required this.store, required this.progress});

  final ProgressStore store;
  final PlayerProgress progress;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'GI & HEADBAND COSMETICS',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.4,
            color: Color(0xFFF4D35E),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: GiCosmetic.values.map((cosmetic) {
            final unlocked = progress.unlockedCosmetics.contains(cosmetic);
            final equipped = progress.equippedCosmetic == cosmetic;
            final canAfford = progress.kiCoins >= cosmetic.cost;
            return GestureDetector(
              onTap: () {
                if (unlocked) {
                  store.equipCosmetic(cosmetic);
                } else if (canAfford) {
                  store.unlockCosmetic(cosmetic);
                }
              },
              child: Container(
                width: 190,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: equipped
                      ? cosmetic.beltColor.withValues(alpha: 0.18)
                      : Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: equipped
                        ? cosmetic.beltColor
                        : (unlocked ? Colors.white24 : Colors.white12),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: cosmetic.giColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: cosmetic.beltColor, width: 3),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cosmetic.name,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: unlocked ? Colors.white : Colors.white54,
                            ),
                          ),
                          Text(
                            equipped
                                ? 'EQUIPPED'
                                : (unlocked
                                      ? 'TAP TO WEAR'
                                      : '${cosmetic.cost} KI'),
                            style: TextStyle(
                              fontSize: 9.5,
                              color: equipped
                                  ? const Color(0xFFF4D35E)
                                  : Colors.white54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

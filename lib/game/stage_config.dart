import 'package:material_ui/material_ui.dart';

enum EnemyArchetype {
  gateGuard,
  spearman,
  assassin,
  armoredBrute,
  warlord,
}

class StageConfig {
  const StageConfig({
    required this.stage,
    required this.stageName,
    required this.enemyName,
    required this.archetype,
    required this.enemyGiColor,
    required this.enemyBeltColor,
    required this.enemyMaxHealth,
    required this.enemyMaxPosture,
    required this.enemyReachBonus,
    required this.enemySpeedMultiplier,
    required this.enemyDamageMultiplier,
    required this.aiCooldownBase,
    required this.guardChance,
    required this.sweepChance,
    required this.hasHawkHazard,
    required this.hasPortcullisAfter,
    required this.skyColors,
    required this.floorColor,
    required this.accentColor,
  });

  static const int totalStages = 5;

  final int stage;
  final String stageName;
  final String enemyName;
  final EnemyArchetype archetype;
  final Color enemyGiColor;
  final Color enemyBeltColor;
  final double enemyMaxHealth;
  final double enemyMaxPosture;
  final double enemyReachBonus;
  final double enemySpeedMultiplier;
  final double enemyDamageMultiplier;
  final double aiCooldownBase;
  final double guardChance;
  final double sweepChance;
  final bool hasHawkHazard;
  final bool hasPortcullisAfter;
  final List<Color> skyColors;
  final Color floorColor;
  final Color accentColor;

  bool get isSpearman => archetype == EnemyArchetype.spearman;
  bool get isArmored =>
      archetype == EnemyArchetype.armoredBrute ||
      archetype == EnemyArchetype.warlord;

  static StageConfig forStage(int stage) {
    return switch (stage) {
      1 => const StageConfig(
        stage: 1,
        stageName: 'CLIFFSIDE GATE',
        enemyName: 'GATE GUARD',
        archetype: EnemyArchetype.gateGuard,
        enemyGiColor: Color(0xFF2E3A59),
        enemyBeltColor: Color(0xFF9E2A2B),
        enemyMaxHealth: 85,
        enemyMaxPosture: 85,
        enemyReachBonus: 0,
        enemySpeedMultiplier: 1.0,
        enemyDamageMultiplier: 0.95,
        aiCooldownBase: 0.64,
        guardChance: 0.02,
        sweepChance: 0.08,
        hasHawkHazard: false,
        hasPortcullisAfter: false,
        skyColors: [Color(0xFF1F162D), Color(0xFF3A1F3D), Color(0xFF221626)],
        floorColor: Color(0xFF3E2F2B),
        accentColor: Color(0xFF9E2A2B),
      ),
      2 => const StageConfig(
        stage: 2,
        stageName: 'BAMBOO COURTYARD',
        enemyName: 'SPEARMAN',
        archetype: EnemyArchetype.spearman,
        enemyGiColor: Color(0xFF1E3A34),
        enemyBeltColor: Color(0xFF52B788),
        enemyMaxHealth: 100,
        enemyMaxPosture: 95,
        enemyReachBonus: 22,
        enemySpeedMultiplier: 0.95,
        enemyDamageMultiplier: 1.05,
        aiCooldownBase: 0.56,
        guardChance: 0.06,
        sweepChance: 0.16,
        hasHawkHazard: false,
        hasPortcullisAfter: true,
        skyColors: [Color(0xFF0E2226), Color(0xFF1A3A3A), Color(0xFF122320)],
        floorColor: Color(0xFF2E352B),
        accentColor: Color(0xFF52B788),
      ),
      3 => const StageConfig(
        stage: 3,
        stageName: 'LANTERN DOJO',
        enemyName: 'ASSASSIN',
        archetype: EnemyArchetype.assassin,
        enemyGiColor: Color(0xFF231942),
        enemyBeltColor: Color(0xFF9F86C0),
        enemyMaxHealth: 95,
        enemyMaxPosture: 85,
        enemyReachBonus: 4,
        enemySpeedMultiplier: 1.25,
        enemyDamageMultiplier: 1.0,
        aiCooldownBase: 0.40,
        guardChance: 0.09,
        sweepChance: 0.36,
        hasHawkHazard: true,
        hasPortcullisAfter: false,
        skyColors: [Color(0xFF1A1423), Color(0xFF3D2645), Color(0xFF221426)],
        floorColor: Color(0xFF453028),
        accentColor: Color(0xFFF4A261),
      ),
      4 => const StageConfig(
        stage: 4,
        stageName: 'WATCHTOWER',
        enemyName: 'ARMORED BRUTE',
        archetype: EnemyArchetype.armoredBrute,
        enemyGiColor: Color(0xFF363945),
        enemyBeltColor: Color(0xFFE07A5F),
        enemyMaxHealth: 130,
        enemyMaxPosture: 135,
        enemyReachBonus: 8,
        enemySpeedMultiplier: 0.82,
        enemyDamageMultiplier: 1.22,
        aiCooldownBase: 0.58,
        guardChance: 0.15,
        sweepChance: 0.15,
        hasHawkHazard: false,
        hasPortcullisAfter: true,
        skyColors: [Color(0xFF121824), Color(0xFF233044), Color(0xFF19202C)],
        floorColor: Color(0xFF3A3D45),
        accentColor: Color(0xFFE07A5F),
      ),
      _ => const StageConfig(
        stage: 5,
        stageName: 'THRONE ROOM',
        enemyName: 'WARLORD',
        archetype: EnemyArchetype.warlord,
        enemyGiColor: Color(0xFF2B1322),
        enemyBeltColor: Color(0xFFFFB703),
        enemyMaxHealth: 165,
        enemyMaxPosture: 145,
        enemyReachBonus: 12,
        enemySpeedMultiplier: 1.12,
        enemyDamageMultiplier: 1.25,
        aiCooldownBase: 0.36,
        guardChance: 0.16,
        sweepChance: 0.30,
        hasHawkHazard: true,
        hasPortcullisAfter: false,
        skyColors: [Color(0xFF240F1B), Color(0xFF4A1828), Color(0xFF241118)],
        floorColor: Color(0xFF3A2226),
        accentColor: Color(0xFFFFB703),
      ),
    };
  }
}

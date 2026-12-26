import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stage_config.dart';

enum GameMode { campaign, endlessTower }

enum Difficulty { normal, master }

enum TechniqueScroll {
  ironPalm(
    id: 'iron_palm',
    name: 'IRON PALM',
    description: '+20% Punch DMG & +25% Guard Break',
    cost: 0,
  ),
  craneKick(
    id: 'crane_kick',
    name: 'CRANE KICK',
    description: '+14 Kick Reach & +15% Kick DMG',
    cost: 100,
  ),
  shadowStep(
    id: 'shadow_step',
    name: 'SHADOW STEP',
    description: '+18% Move Speed & Wider Parry Window',
    cost: 180,
  ),
  dragonSweep(
    id: 'dragon_sweep',
    name: 'DRAGON SWEEP',
    description: '+25% Sweep DMG & +10 Posture on Hit',
    cost: 240,
  );

  const TechniqueScroll({
    required this.id,
    required this.name,
    required this.description,
    required this.cost,
  });

  final String id;
  final String name;
  final String description;
  final int cost;

  static TechniqueScroll? fromId(String id) {
    for (final s in values) {
      if (s.id == id) return s;
    }
    return null;
  }
}

enum GiCosmetic {
  classicWhite(
    id: 'classic_white',
    name: 'CLASSIC IVORY',
    giColor: Color(0xFFF3EFE6),
    beltColor: Color(0xFFD62828),
    cost: 0,
  ),
  midnightRonin(
    id: 'midnight_ronin',
    name: 'MIDNIGHT RONIN',
    giColor: Color(0xFF1F2430),
    beltColor: Color(0xFFF4D35E),
    cost: 120,
  ),
  emeraldBamboo(
    id: 'emerald_bamboo',
    name: 'JADE SHADOW',
    giColor: Color(0xFF1B4332),
    beltColor: Color(0xFF95D5B2),
    cost: 200,
  ),
  crimsonWarlord(
    id: 'crimson_warlord',
    name: 'CRIMSON MASTER',
    giColor: Color(0xFF6A040F),
    beltColor: Color(0xFFFFB703),
    cost: 320,
  );

  const GiCosmetic({
    required this.id,
    required this.name,
    required this.giColor,
    required this.beltColor,
    required this.cost,
  });

  final String id;
  final String name;
  final Color giColor;
  final Color beltColor;
  final int cost;

  static GiCosmetic fromId(String? id) {
    for (final c in values) {
      if (c.id == id) return c;
    }
    return GiCosmetic.classicWhite;
  }
}

class PlayerProgress {
  const PlayerProgress({
    this.highestUnlockedStage = 1,
    this.bestTowerFloor = 0,
    this.kiCoins = 0,
    this.fortressClears = 0,
    this.unlockedScrolls = const {TechniqueScroll.ironPalm},
    this.equippedScrolls = const [TechniqueScroll.ironPalm],
    this.unlockedCosmetics = const {GiCosmetic.classicWhite},
    this.equippedCosmetic = GiCosmetic.classicWhite,
    this.soundEnabled = true,
    this.totalParries = 0,
    this.difficulty = Difficulty.normal,
  });

  static const int maxEquippedScrolls = 2;

  final int highestUnlockedStage;
  final int bestTowerFloor;
  final int kiCoins;
  final int fortressClears;
  final Set<TechniqueScroll> unlockedScrolls;
  final List<TechniqueScroll> equippedScrolls;
  final Set<GiCosmetic> unlockedCosmetics;
  final GiCosmetic equippedCosmetic;
  final bool soundEnabled;
  final int totalParries;
  final Difficulty difficulty;

  PlayerProgress copyWith({
    int? highestUnlockedStage,
    int? bestTowerFloor,
    int? kiCoins,
    int? fortressClears,
    Set<TechniqueScroll>? unlockedScrolls,
    List<TechniqueScroll>? equippedScrolls,
    Set<GiCosmetic>? unlockedCosmetics,
    GiCosmetic? equippedCosmetic,
    bool? soundEnabled,
    int? totalParries,
    Difficulty? difficulty,
  }) {
    return PlayerProgress(
      highestUnlockedStage: highestUnlockedStage ?? this.highestUnlockedStage,
      bestTowerFloor: bestTowerFloor ?? this.bestTowerFloor,
      kiCoins: kiCoins ?? this.kiCoins,
      fortressClears: fortressClears ?? this.fortressClears,
      unlockedScrolls: unlockedScrolls ?? this.unlockedScrolls,
      equippedScrolls: equippedScrolls ?? this.equippedScrolls,
      unlockedCosmetics: unlockedCosmetics ?? this.unlockedCosmetics,
      equippedCosmetic: equippedCosmetic ?? this.equippedCosmetic,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      totalParries: totalParries ?? this.totalParries,
      difficulty: difficulty ?? this.difficulty,
    );
  }

  Map<String, dynamic> toJson() => {
    'highestUnlockedStage': highestUnlockedStage,
    'bestTowerFloor': bestTowerFloor,
    'kiCoins': kiCoins,
    'fortressClears': fortressClears,
    'unlockedScrolls': unlockedScrolls.map((s) => s.id).toList(),
    'equippedScrolls': equippedScrolls.map((s) => s.id).toList(),
    'unlockedCosmetics': unlockedCosmetics.map((c) => c.id).toList(),
    'equippedCosmetic': equippedCosmetic.id,
    'soundEnabled': soundEnabled,
    'totalParries': totalParries,
    'difficulty': difficulty.name,
  };

  factory PlayerProgress.fromJson(Map<String, dynamic> json) {
    final unlockedScrolls = <TechniqueScroll>{TechniqueScroll.ironPalm};
    final rawUnlockedScrolls = json['unlockedScrolls'];
    if (rawUnlockedScrolls is List) {
      for (final id in rawUnlockedScrolls) {
        final s = TechniqueScroll.fromId(id.toString());
        if (s != null) unlockedScrolls.add(s);
      }
    }

    final equippedScrolls = <TechniqueScroll>[];
    final rawEquipped = json['equippedScrolls'];
    if (rawEquipped is List) {
      for (final id in rawEquipped) {
        final s = TechniqueScroll.fromId(id.toString());
        if (s != null &&
            unlockedScrolls.contains(s) &&
            equippedScrolls.length < maxEquippedScrolls &&
            !equippedScrolls.contains(s)) {
          equippedScrolls.add(s);
        }
      }
    }

    final unlockedCosmetics = <GiCosmetic>{GiCosmetic.classicWhite};
    final rawCosmetics = json['unlockedCosmetics'];
    if (rawCosmetics is List) {
      for (final id in rawCosmetics) {
        unlockedCosmetics.add(GiCosmetic.fromId(id.toString()));
      }
    }

    final equippedCosmetic = GiCosmetic.fromId(
      json['equippedCosmetic']?.toString(),
    );

    return PlayerProgress(
      highestUnlockedStage: ((json['highestUnlockedStage'] as num?)?.toInt() ??
              1)
          .clamp(1, StageConfig.totalStages),
      bestTowerFloor: ((json['bestTowerFloor'] as num?)?.toInt() ?? 0).clamp(
        0,
        9999,
      ),
      kiCoins: ((json['kiCoins'] as num?)?.toInt() ?? 0).clamp(0, 999999),
      fortressClears: ((json['fortressClears'] as num?)?.toInt() ?? 0).clamp(
        0,
        9999,
      ),
      unlockedScrolls: unlockedScrolls,
      equippedScrolls: equippedScrolls,
      unlockedCosmetics: unlockedCosmetics,
      equippedCosmetic: unlockedCosmetics.contains(equippedCosmetic)
          ? equippedCosmetic
          : GiCosmetic.classicWhite,
      soundEnabled: json['soundEnabled'] is bool
          ? json['soundEnabled'] as bool
          : true,
      totalParries: ((json['totalParries'] as num?)?.toInt() ?? 0).clamp(
        0,
        999999,
      ),
      difficulty: json['difficulty'] == Difficulty.master.name
          ? Difficulty.master
          : Difficulty.normal,
    );
  }
}

/// Persistent store for campaign progress, scrolls, cosmetics, and Endless Tower scores.
class ProgressStore extends ChangeNotifier {
  ProgressStore({PlayerProgress? initial, this.prefs})
    : _progress = initial ?? const PlayerProgress();

  static const String _storageKey = 'kurokaze_progress_v1';

  final SharedPreferences? prefs;
  PlayerProgress _progress;

  PlayerProgress get progress => _progress;

  static Future<ProgressStore> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        return ProgressStore(
          initial: PlayerProgress.fromJson(decoded),
          prefs: prefs,
        );
      }
      return ProgressStore(prefs: prefs);
    } catch (_) {
      return ProgressStore();
    }
  }

  Future<void> _persist() async {
    notifyListeners();
    final storage = prefs;
    if (storage == null) return;
    await storage.setString(_storageKey, jsonEncode(_progress.toJson()));
  }

  Future<void> recordCampaignStageCleared(
    int clearedStage, {
    int kiReward = 45,
  }) async {
    final nextUnlocked = (clearedStage + 1).clamp(1, StageConfig.totalStages);
    final unlockedScrolls = {..._progress.unlockedScrolls};
    final unlockedCosmetics = {..._progress.unlockedCosmetics};

    // Milestone unlocks through gameplay in addition to Ki Coins
    if (clearedStage >= 1) unlockedScrolls.add(TechniqueScroll.craneKick);
    if (clearedStage >= 2) {
      unlockedScrolls.add(TechniqueScroll.shadowStep);
      unlockedCosmetics.add(GiCosmetic.midnightRonin);
    }
    if (clearedStage >= 3) {
      unlockedScrolls.add(TechniqueScroll.dragonSweep);
      unlockedCosmetics.add(GiCosmetic.emeraldBamboo);
    }

    _progress = _progress.copyWith(
      highestUnlockedStage: nextUnlocked > _progress.highestUnlockedStage
          ? nextUnlocked
          : _progress.highestUnlockedStage,
      kiCoins: _progress.kiCoins + kiReward,
      unlockedScrolls: unlockedScrolls,
      unlockedCosmetics: unlockedCosmetics,
    );
    await _persist();
  }

  Future<void> recordCampaignVictory({int kiReward = 150}) async {
    final unlockedCosmetics = {
      ..._progress.unlockedCosmetics,
      GiCosmetic.crimsonWarlord,
    };
    _progress = _progress.copyWith(
      highestUnlockedStage: StageConfig.totalStages,
      fortressClears: _progress.fortressClears + 1,
      kiCoins: _progress.kiCoins + kiReward,
      unlockedCosmetics: unlockedCosmetics,
    );
    await _persist();
  }

  Future<void> recordTowerFloorCleared(int floor, {int kiReward = 30}) async {
    _progress = _progress.copyWith(
      bestTowerFloor: floor > _progress.bestTowerFloor
          ? floor
          : _progress.bestTowerFloor,
      kiCoins: _progress.kiCoins + kiReward,
    );
    await _persist();
  }

  Future<bool> unlockScroll(TechniqueScroll scroll) async {
    if (_progress.unlockedScrolls.contains(scroll)) return true;
    if (_progress.kiCoins < scroll.cost) return false;
    _progress = _progress.copyWith(
      kiCoins: _progress.kiCoins - scroll.cost,
      unlockedScrolls: {..._progress.unlockedScrolls, scroll},
    );
    await _persist();
    return true;
  }

  Future<void> toggleEquipScroll(TechniqueScroll scroll) async {
    if (!_progress.unlockedScrolls.contains(scroll)) return;
    final equipped = [..._progress.equippedScrolls];
    if (equipped.contains(scroll)) {
      equipped.remove(scroll);
    } else {
      if (equipped.length >= PlayerProgress.maxEquippedScrolls) {
        equipped.removeAt(0);
      }
      equipped.add(scroll);
    }
    _progress = _progress.copyWith(equippedScrolls: equipped);
    await _persist();
  }

  Future<bool> unlockCosmetic(GiCosmetic cosmetic) async {
    if (_progress.unlockedCosmetics.contains(cosmetic)) return true;
    if (_progress.kiCoins < cosmetic.cost) return false;
    _progress = _progress.copyWith(
      kiCoins: _progress.kiCoins - cosmetic.cost,
      unlockedCosmetics: {..._progress.unlockedCosmetics, cosmetic},
      equippedCosmetic: cosmetic,
    );
    await _persist();
    return true;
  }

  Future<void> equipCosmetic(GiCosmetic cosmetic) async {
    if (!_progress.unlockedCosmetics.contains(cosmetic)) return;
    _progress = _progress.copyWith(equippedCosmetic: cosmetic);
    await _persist();
  }

  Future<void> toggleSound() async {
    _progress = _progress.copyWith(soundEnabled: !_progress.soundEnabled);
    await _persist();
  }

  Future<void> recordParry() async {
    _progress = _progress.copyWith(totalParries: _progress.totalParries + 1);
    await _persist();
  }

  Future<void> toggleDifficulty() async {
    final next = _progress.difficulty == Difficulty.normal
        ? Difficulty.master
        : Difficulty.normal;
    _progress = _progress.copyWith(difficulty: next);
    await _persist();
  }
}

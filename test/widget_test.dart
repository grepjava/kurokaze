import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurokaze/game/fighter.dart';
import 'package:kurokaze/game/hazards.dart';
import 'package:kurokaze/game/progression.dart';
import 'package:kurokaze/game/sound_controller.dart';
import 'package:kurokaze/game/stage_config.dart';
import 'package:kurokaze/game/telemetry.dart';
import 'package:kurokaze/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Dojo Hub renders progression and launches campaign arena', (
    WidgetTester tester,
  ) async {
    final store = ProgressStore(
      initial: const PlayerProgress(kiCoins: 150, bestTowerFloor: 4),
    );
    await tester.pumpWidget(KurokazeApp(store: store));

    expect(find.text('FORTRESS CAMPAIGN'), findsOneWidget);
    expect(find.text('ENDLESS TOWER'), findsOneWidget);
    expect(find.textContaining('TECHNIQUE SCROLLS'), findsOneWidget);
    expect(find.text('GI & HEADBAND COSMETICS'), findsOneWidget);

    await tester.tap(find.text('FIGHT'));
    await tester.pump();

    expect(find.text('KUROKAZE'), findsOneWidget);
    expect(find.text('GATE GUARD'), findsOneWidget);
    expect(find.textContaining('STAGE 1/5'), findsOneWidget);
    expect(find.text('PARRY'), findsOneWidget);
    expect(find.text('STANCE'), findsOneWidget);
    expect(find.text('PUNCH'), findsOneWidget);
    expect(find.text('KICK'), findsOneWidget);
    expect(find.text('SWEEP'), findsOneWidget);
    expect(find.text('BOW'), findsOneWidget);
    expect(find.textContaining('STEP 1/4'), findsOneWidget);

    await tester.tap(find.text('SKIP'));
    await tester.pump();
    expect(find.textContaining('STEP 1/4'), findsNothing);

    await tester.tap(find.text('DOJO'));
    await tester.pump();
    expect(find.text('FORTRESS CAMPAIGN'), findsOneWidget);
  });

  group('FighterComponent combat rules', () {
    FighterComponent makeFighter() => FighterComponent(
      isPlayer: true,
      giColor: Colors.white,
      beltColor: Colors.red,
      position: Vector2(100, 340),
    );

    test('timed guard parries incoming strikes and restores posture and HP', () {
      final f = makeFighter()
        ..health = 80
        ..posture = 50;
      f.setGuard(true);
      final outcome = f.takeHit(
        18,
        height: StrikeHeight.high,
        knockbackDir: -1,
      );
      expect(outcome, HitOutcome.parried);
      expect(f.posture, greaterThan(50));
      expect(f.health, 88);
    });

    test('held guard blocks mid/high strikes but loses to low sweep', () {
      final f = makeFighter();
      f.setGuard(true);
      f.update(FighterComponent.parryWindowSeconds + 0.05);

      final blocked = f.takeHit(
        12,
        height: StrikeHeight.mid,
        knockbackDir: -1,
      );
      expect(blocked, HitOutcome.blocked);
      expect(f.posture, lessThan(100));

      final swept = f.takeHit(
        13,
        height: StrikeHeight.low,
        knockbackDir: -1,
      );
      expect(swept, HitOutcome.hit);
      expect(f.action, FighterAction.hitstun);
    });

    test('depleting posture while blocking triggers guard break', () {
      final f = makeFighter()..posture = 10;
      f.setGuard(true);
      f.update(FighterComponent.parryWindowSeconds + 0.05);

      final outcome = f.takeHit(
        18,
        height: StrikeHeight.high,
        knockbackDir: -1,
      );
      expect(outcome, HitOutcome.guardBroken);
      expect(f.action, FighterAction.guardBreak);
    });
  });

  group('Phase 3 fortress stages and hazards', () {
    test('defines 5 distinct stages and enemy archetypes', () {
      final stages = List.generate(
        StageConfig.totalStages,
        (i) => StageConfig.forStage(i + 1),
      );
      expect(stages.length, 5);
      expect(stages.map((s) => s.archetype).toSet().length, 5);
      expect(stages[1].isSpearman, isTrue);
      expect(stages[1].enemyReachBonus, greaterThan(0));
      expect(stages[1].hasPortcullisAfter, isTrue);
      expect(stages[2].hasHawkHazard, isTrue);
      expect(stages[3].isArmored, isTrue);
      expect(stages[3].hasPortcullisAfter, isTrue);
      expect(stages[4].archetype, EnemyArchetype.warlord);
      expect(stages[4].hasHawkHazard, isTrue);
    });

    test('WarlordHawk can be deflected, parried, ducked, or hit player', () {
      FighterComponent makePlayer() => FighterComponent(
        isPlayer: true,
        giColor: Colors.white,
        beltColor: Colors.red,
        position: Vector2(300, 340),
      );

      WarlordHawkComponent makeActiveHawk(double x) {
        final h = WarlordHawkComponent(floorY: 340, fromRight: true);
        h.update(0.6); // finish warning telegraph
        h.position.x = x;
        return h;
      }

      final p1 = makePlayer()..posture = 60;
      p1.startPunch();
      p1.update(0.14);
      expect(makeActiveHawk(345).checkInteraction(p1), HawkOutcome.deflected);
      expect(p1.posture, greaterThanOrEqualTo(75));

      final p2 = makePlayer();
      p2.setGuard(true);
      expect(makeActiveHawk(310).checkInteraction(p2), HawkOutcome.parried);

      final p3 = makePlayer();
      p3.startSweep();
      expect(makeActiveHawk(310).checkInteraction(p3), HawkOutcome.dodged);
      expect(p3.health, 100);

      final p4 = makePlayer();
      expect(makeActiveHawk(310).checkInteraction(p4), HawkOutcome.hitPlayer);
      expect(p4.health, lessThan(100));
    });

    test('PortcullisGate allows safe passage when open and crushes when falling', () {
      final gate = PortcullisGateComponent(gateX: 500, floorY: 340);
      final player = FighterComponent(
        isPlayer: true,
        giColor: Colors.white,
        beltColor: Colors.red,
        position: Vector2(500, 340),
      );

      expect(gate.isOpenForPassage, isTrue);
      expect(gate.checkPlayerCollision(player), isFalse);
      expect(player.health, 100);

      gate.update(gate.openDuration + 0.01);
      gate.update(0.16);
      expect(gate.isCrushing, isTrue);
      expect(gate.checkPlayerCollision(player), isTrue);
      expect(player.health, lessThan(100));
    });
  });

  group('Phase 4 progression, scrolls, cosmetics and Endless Tower', () {
    test('ProgressStore tracks campaign milestones, tower floors and Ki coins', () async {
      final store = ProgressStore();
      await store.recordCampaignStageCleared(1, kiReward: 50);
      expect(store.progress.highestUnlockedStage, 2);
      expect(store.progress.kiCoins, 50);
      expect(store.progress.unlockedScrolls, contains(TechniqueScroll.craneKick));

      await store.recordTowerFloorCleared(7, kiReward: 65);
      expect(store.progress.bestTowerFloor, 7);
      expect(store.progress.kiCoins, 115);

      await store.recordCampaignVictory(kiReward: 150);
      expect(store.progress.fortressClears, 1);
      expect(
        store.progress.unlockedCosmetics,
        contains(GiCosmetic.crimsonWarlord),
      );
    });

    test('scroll unlocking and 2-scroll loadout cap work cleanly', () async {
      final store = ProgressStore(
        initial: const PlayerProgress(kiCoins: 500),
      );
      expect(await store.unlockScroll(TechniqueScroll.craneKick), isTrue);
      expect(await store.unlockScroll(TechniqueScroll.shadowStep), isTrue);

      await store.toggleEquipScroll(TechniqueScroll.craneKick);
      expect(store.progress.equippedScrolls, [
        TechniqueScroll.ironPalm,
        TechniqueScroll.craneKick,
      ]);

      // Equipping a 3rd scroll replaces the oldest slot (max 2)
      await store.toggleEquipScroll(TechniqueScroll.shadowStep);
      expect(store.progress.equippedScrolls, [
        TechniqueScroll.craneKick,
        TechniqueScroll.shadowStep,
      ]);
    });

    test('PlayerProgress JSON round-trip preserves state', () {
      const original = PlayerProgress(
        highestUnlockedStage: 4,
        bestTowerFloor: 12,
        kiCoins: 340,
        fortressClears: 2,
        unlockedScrolls: {
          TechniqueScroll.ironPalm,
          TechniqueScroll.shadowStep,
        },
        equippedScrolls: [TechniqueScroll.shadowStep],
        unlockedCosmetics: {
          GiCosmetic.classicWhite,
          GiCosmetic.midnightRonin,
        },
        equippedCosmetic: GiCosmetic.midnightRonin,
      );
      final restored = PlayerProgress.fromJson(original.toJson());
      expect(restored.highestUnlockedStage, 4);
      expect(restored.bestTowerFloor, 12);
      expect(restored.kiCoins, 340);
      expect(restored.fortressClears, 2);
      expect(restored.equippedScrolls, [TechniqueScroll.shadowStep]);
      expect(restored.equippedCosmetic, GiCosmetic.midnightRonin);
    });

    test('Endless Tower scales enemy stats across tiers', () {
      final floor1 = StageConfig.forTowerFloor(1);
      final floor6 = StageConfig.forTowerFloor(6);
      expect(floor1.stageName, 'TOWER FLOOR 1');
      expect(floor6.stageName, 'TOWER FLOOR 6');
      expect(floor6.enemyMaxHealth, greaterThan(floor1.enemyMaxHealth));
      expect(floor6.enemyName, contains('+1'));
    });
  });

  group('Phase 5 audio, telemetry and soft-launch readiness', () {
    test('SoundController respects mute state safely in headless mode', () async {
      final sound = SoundController(enabled: true, headless: true);
      expect(sound.enabled, isTrue);
      await sound.play(SfxEvent.parry);
      sound.setEnabled(false);
      expect(sound.enabled, isFalse);
      await sound.play(SfxEvent.hit);
      await sound.dispose();
    });

    test('GameTelemetry records funnel events and counts', () {
      final captured = <String>[];
      final telemetry = GameTelemetry(onEvent: (e) => captured.add(e.name));
      telemetry.track('stage_start', {'stage': 1});
      telemetry.track('parry_landed', {'stage': 1});
      telemetry.track('parry_landed', {'stage': 1});
      telemetry.track('stage_clear', {'stage': 1});

      expect(telemetry.count('parry_landed'), 2);
      expect(telemetry.count('stage_clear'), 1);
      expect(captured, [
        'stage_start',
        'parry_landed',
        'parry_landed',
        'stage_clear',
      ]);
    });

    test('ProgressStore toggles sound, difficulty and tracks total parries', () async {
      final store = ProgressStore();
      expect(store.progress.soundEnabled, isTrue);
      await store.toggleSound();
      expect(store.progress.soundEnabled, isFalse);
      expect(store.progress.difficulty, Difficulty.normal);
      await store.toggleDifficulty();
      expect(store.progress.difficulty, Difficulty.master);
      await store.recordParry();
      await store.recordParry();
      expect(store.progress.totalParries, 2);
    });
  });
}

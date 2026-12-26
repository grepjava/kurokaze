import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurokaze/game/fighter.dart';
import 'package:kurokaze/game/hazards.dart';
import 'package:kurokaze/game/stage_config.dart';
import 'package:kurokaze/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Kurokaze app renders HUD, stage title and controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const KurokazeApp());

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
  });

  group('FighterComponent combat rules', () {
    FighterComponent makeFighter() => FighterComponent(
      isPlayer: true,
      giColor: Colors.white,
      beltColor: Colors.red,
      position: Vector2(100, 340),
    );

    test('timed guard parries incoming strikes and restores posture', () {
      final f = makeFighter()..posture = 50;
      f.setGuard(true);
      final outcome = f.takeHit(
        18,
        height: StrikeHeight.high,
        knockbackDir: -1,
      );
      expect(outcome, HitOutcome.parried);
      expect(f.posture, greaterThan(50));
      expect(f.health, 100);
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

      // Deflect with mid punch in active window
      final p1 = makePlayer()..posture = 60;
      p1.startPunch();
      p1.update(0.14); // inside active hit window
      expect(makeActiveHawk(345).checkInteraction(p1), HawkOutcome.deflected);
      expect(p1.posture, greaterThanOrEqualTo(75));

      // Parry in parry window
      final p2 = makePlayer();
      p2.setGuard(true);
      expect(makeActiveHawk(310).checkInteraction(p2), HawkOutcome.parried);

      // Duck with sweep
      final p3 = makePlayer();
      p3.startSweep();
      expect(makeActiveHawk(310).checkInteraction(p3), HawkOutcome.dodged);
      expect(p3.health, 100);

      // Hit undefended player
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

      // Advance past open duration into falling crush window
      gate.update(gate.openDuration + 0.01);
      gate.update(0.16); // dropProgress > 0.55 while falling
      expect(gate.isCrushing, isTrue);
      expect(gate.checkPlayerCollision(player), isTrue);
      expect(player.health, lessThan(100));
    });
  });
}

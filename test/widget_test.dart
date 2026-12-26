import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurokaze/game/fighter.dart';
import 'package:kurokaze/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Kurokaze app renders HUD and Phase 1 controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const KurokazeApp());

    expect(find.text('KUROKAZE'), findsOneWidget);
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
}

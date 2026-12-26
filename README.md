# Kurokaze

A mobile-first, 2D side-scrolling martial arts fighter built with **Flutter** and **Flame**, inspired by the classic *Karateka*.

## Features
- **Tactile Combat Loop**: Timed `0.20s` parry window, posture/guard-break staggers, low sweeps that bypass standing guard, sprinting flying kicks, hit-stop, camera shake, dynamic zoom, sparks, shockwaves, and haptics.
- **Karateka Bow Mechanic**: Bow before striking to earn `RESPECT +20% KI`; strike an opponent mid-bow and they become `ENRAGED`.
- **5-Chapter Fortress Campaign**:
  1. *Cliffside Gate* — Gate Guard
  2. *Bamboo Courtyard* — Spearman (extended reach) + Portcullis Gate hazard
  3. *Lantern Dojo* — Assassin (high speed & sweeps) + Warlord's Hawk hazard
  4. *Watchtower* — Armored Brute (heavy posture) + Portcullis Gate hazard
  5. *Throne Room* — Warlord Boss + Warlord's Hawk hazard
- **Progression & Replayability**:
  - Persistent save data (`shared_preferences`) for unlocked chapters, Ki Coins, parries, and Endless Tower records.
  - **4 Technique Scrolls** (*Iron Palm*, *Crane Kick*, *Shadow Step*, *Dragon Sweep*) — equip up to 2.
  - **4 Gi & Headband Cosmetics** (*Classic Ivory*, *Midnight Ronin*, *Jade Shadow*, *Crimson Master*).
  - **Endless Tower** mode with infinitely scaling encounters.
- **Mobile-First Controls & Audio**:
  - Full-bleed responsive viewport, 2-thumb ergonomic HUD, arena swipe gestures, 4-step contextual tutorial, and bundled retro-modern SFX with mute toggle.

## Controls
- **Touch**: On-screen `◀` / `▶`, `PARRY`, `BOW`, `STANCE`, `PUNCH`, `KICK`, `SWEEP` buttons, plus arena swipes (`↓` sweep, `↑` kick, `→` sprint/flying kick, `←` quick parry).
- **Keyboard**: `A`/`D` or `←`/`→` move, `S`/`↓`/`Shift` guard/parry, `Space` stance, `J`/`Z` punch, `K`/`X` kick, `L`/`C` sweep, `B` bow, `R` restart.

## Development & Release Builds

```bash
# Analyze and run tests
flutter analyze
flutter test

# Run locally
flutter run

# Release builds
flutter build apk --release
flutter build appbundle --release
flutter build ios --release
flutter build linux --release
```

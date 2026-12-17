# DPS Calculator

A damage calculator for Tom Clancy's The Division 2: enter the values from your Weapon Stats
page, switch on the talents, gear sets and exotics you run, and see sustained DPS, burst DPS
and every hit type against armor and health, in and out of cover.

This is a fan project and is not affiliated with Ubisoft, Massive Entertainment or Red Storm. All
trademarks belong to their respective owners and are used for informational purposes only.

<p>
  <img src="Docs/AppStore/Screenshots/en/01-calculator.png" width="230" alt="Calculator">
  <img src="Docs/AppStore/Screenshots/en/04-modifiers.png" width="230" alt="Modifiers">
  <img src="Docs/AppStore/Screenshots/en/02-breakdown.png" width="230" alt="Damage breakdown">
</p>

[App Store](https://apps.apple.com/app/id1456609348)

## Damage model

The calculator follows the community damage model for the current game (Year 8, Red Horizon):
an additive weapon damage pool, total weapon damage and every amplified source as separate
multipliers, crit and headshot damage adding together, and damage to armor *or* health per hit.
[Docs/DamageModel.md](Docs/DamageModel.md) explains the formula, the bucket of every bonus, the
open questions and all sources. [Docs/Validation.md](Docs/Validation.md) describes the
cross-check against djtickle's calculator. The *DPS over time* panel charts nonstop fire with
reloads and stacking talents building up; the same document lists how each one gains stacks.

The talent, gear set and exotic values live in
`Packages/DamageEngine/Sources/DamageEngine/Resources/modifiers.json` and were checked against
[div2hub/game-data](https://github.com/div2hub/game-data) (CC BY 4.0). The gun list
(`weapons.json` next to it) is generated from the same dataset by `Scripts/import_weapons.py`.

## Builds and links

Four build slots (A–D) can be compared side by side, shared as `dpscalculator://` links and
filled from pasted djtickle calculator links. [Docs/BuildLinks.md](Docs/BuildLinks.md) describes
the saved format, the link format and how djtickle's fields map.

## Building

Requirements: Xcode 27.2 or later (the iOS 27.1 SDK has the iPhone Duo APIs), iOS 18 deployment target, [XcodeGen](https://github.com/yonaskolb/XcodeGen)
when changing `project.yml`.

```sh
xcodegen generate                                   # only after editing project.yml
swift test --package-path Packages/DamageEngine     # formula and catalog tests (macOS)
xcodebuild test -project DPSCalculator.xcodeproj -scheme DPSCalculator \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

`DPSCalculatorUITests` walks through every screen in English and German and keeps screenshots;
`AppStoreScreenshotTests` produces the App Store screenshots.

## Structure

```
DPSCalculator/                 SwiftUI app (Swift 6, iOS 18+, Liquid Glass on iOS 26)
  App/                         app entry, tabs, cold-start reveal
  Features/Calculator|Modifiers|Map|Intel/
  DesignSystem/                colors with tested contrast, Borda typography, HUD panels
  Media/                       background video and audio
  Persistence/                 saved inputs and settings
Packages/DamageEngine/         pure-Swift damage engine, modifier data and gun list, with tests
Scripts/                       data import (gun list from div2hub/game-data)
DPSCalculatorTests/            unit tests (Swift Testing)
DPSCalculatorUITests/          screen tour and App Store screenshots
Docs/                          damage model, validation, App Store metadata, plan
```

## Credits

Inspired by MarcoStyle's DPS sheet (original reference in `Docs/reference/`). Game data from
div2hub/game-data, licensed CC BY 4.0. Borda font by The Northern Block.

## License

MIT, see [LICENSE](LICENSE).

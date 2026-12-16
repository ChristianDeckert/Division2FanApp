# DPS Calculator (Division2FanApp) — Modernization Plan

## Context

`github.com/ChristianDeckert/Division2FanApp` is a 2019 iOS "DPS Calculator" for The Division 2.
- **State:** last commit 2020-03-30, v1.0.5 build 10, bundle id
  `com.christiandeckertapps.dpscalculator`, team `C7G26D2828`, iPhone-only, display name "DPS".
- **Stack:** UIKit, XIBs, an empty CocoaPods setup, Swift 5.0, iOS 11–13.4, Travis CI.
- **Math:** all of it sits in one ~400-line `switch` in
  `Division2FanApp/Logic/DpsCalculator.swift`, fed by 9 inputs. The only test is
  `XCTAssertTrue(true)`.

**Goals**
1. Modern Swift: Swift 6, SwiftUI, `@Observable`, Swift Testing.
2. A premium redesign that keeps the brand: SHD orange `#ED7333` on black, the Borda font, the
   gameplay video background and the soundtrack. **Readability first:** the old UI is hard to
   read, with orange text on a blurred background. The new UI uses bolder type, high contrast
   and solid panels behind all text.
3. A correct damage model for today's game. Research found the 2019 formula is outdated in
   several ways:
   - "Damage to Elites" was **removed** in TU8 (Warlords of New York, March 2020).
   - Since Gear 2.0, bonuses add up inside shared buckets, and "amplified" talents are separate
     multipliers.
   - Crit damage and headshot damage **add together**.
   - Damage to armor and damage to health never apply to the same hit.
   - New stats: Total Weapon Damage, damage to target out of cover, and Expertise.

**User decisions**
- Minimum iOS 18. Liquid Glass behind `#available(iOS 26, *)`, with a material fallback below.
- Engine scope: the core formula plus a data-driven list of toggleable talent and gear-set
  modifiers. No piece-by-piece build planner.
- Keep **all** media: 3 videos, the soundtrack and the loot sound.
- Clone into `/Volumes/Workspace/Workspace/DPSCalc` and branch `feature/swiftui-modernization`
  from `master`. Rewrite in place. **No commits or pushes until the user asks.**

## Damage model (research result, to be written up in `Docs/DamageModel.md`)

This is community consensus. It has stayed the same from TU8 through Red Horizon (TU30, August
2026). Ubisoft has never published the formula.

**Damage per hit**
```
hit = cardDamage                               // gold weapon-card number = Base × (1 + ΣWD)
    × (1 + ΣWD_cond) / (1 + ΣWD_card)          // only for conditional WD talents (Optimist, C&P…)
    × (1 + ΣTWD)                               // Vigilance, Focus, Obliterate, Composure, Spark…
    × Π(1 + amp_i)                             // Glass Cannon, Spotter, Ranger, Sadist… (each own ×)
    × (1 + CHD·crit + HSD·headshot)            // additive; CHD includes the 25% base
    × (1 + (target has armor ? DtA : DtH))     // mutually exclusive per hit
    × (1 + DtTOC·outOfCover)
```

**Averages and DPS**
- `avg = … × (1 + min(CHC, cap)·CHD + hsRate·HSD) × (1 + DtA·armorShare + DtH·(1−armorShare)) × (1 + DtTOC·oocShare)`
- `cap = 0.60`, with an override for events such as Redline (85%).
- `burstDPS = avg × RPM/60`
- `sustainedDPS = mag·avg / (mag·60/RPM + reload)`. This matches the community Gear Spreadsheet;
  optionally add aim time to the reload.

**Weapon class presets**, current as of Y8S3.2. They fill in defaults and show the built-in
bonus as a hint. Every class also has a first core of +15% weapon-type damage (22.5% on
Prototype).

| Class | 2nd core | Built-in HSD |
|---|---|---|
| AR | 21% DtH | 55% |
| LMG | 12% DtTOC | 65% |
| SMG | 21% CHC | 50% |
| Shotgun | 12% DtA | 45% |
| Rifle | **34% CHD** (was 17%) | **80%** (was 60%) |
| MMR | 111% HSD | – |
| Pistol | – | 100% |

The two Rifle changes came in Y8S3.2 (Oct 2026).

**Setting:** "Total Weapon Damage as its own multiplier", on by default. The sources disagree
here:
- Vikeman45, MeinMMO and djtickle treat TWD as a separate multiplier.
- Some calculators fold it into the weapon damage pool.

**Targets**
- Before: 8 cards (NPC/Elite × cover × armor/health).
- Now: **4 targets** (Armor/Health × In/Out of cover) plus a **"Mixed fight"** case. "Mixed fight"
  uses headshot rate, armor share and out-of-cover share, by default 0 / 0.6 / 0.7.
- Each target shows body, crit body, head, crit head, average hit, burst DPS and sustained DPS.

**Still uncertain** (noted in the docs and marked `"confidence": "disputed"` in the data)
- **Striker:** TWD or amplifier? The tooltip says "amplify total weapon damage". Default: TWD.
- **Heartbreaker:** the tooltip now says "amplified", so it is treated as an amplifier.
- **Expertise:** +1% per grade, cap 30 (Ubisoft). Is it in the weapon damage pool or a base
  multiplier? Default: weapon damage pool, which is already in the card damage.
- **Built-in HSD:** is the weapon's built-in HSD already part of the in-game Stats screen value?
  Settle this in step 2 by checking against the Gear Spreadsheet's ACR example
  (sustained ≈ 377.6k).
- **Damage past armor:** does damage beyond what breaks the armor carry into health? Not
  documented. The engine doesn't model the overflow.

## Modifier catalog (`modifiers.json`, data-driven)

**Entry format:** `{ id, kind (talent|gearSet|brand|exotic|specialization|watch|seasonal),
name: {en, de}, effects: [{ bucket, valuePerStack, condition }], maxStacks, perfectVariant?,
patch, sourceId, confidence (official|community|disputed) }`.

**Buckets:** `weaponDamage` (conditional only), `totalWeaponDamage`, `amplifier`, `critChance`,
`critDamage`, `headshotDamage`, `damageToArmor`, `damageToHealth`, `damageToTargetOutOfCover`,
`rateOfFire`, `magazineSize`, `reloadSpeed`.

**Conditions:** `always`, `headshotOnly`, `vsArmor`, `vsHealth`, `outOfCoverOnly`.

**Initial entries.** Values are normal / Perfect, as of Y8S3.3.

| Bucket | Entries |
|---|---|
| TWD | Vigilance 25, Composure 15/20, Focus 50/60, Obliterate 1%×20/24, Spark 15/18, Companion 15/20, Gunslinger 23/28, Concussion 25/35, Wicked 18, Overwatch 12/14, Striker 0.65%×100 (chest 0.9%×200, disputed), Future Initiative 15, System Corruption ≤20 |
| Weapon damage (conditional) | Optimist 35/45, Close & Personal 30/38, Streamline 42/47, Unhinged 18/22, Rifleman 50/66, Overwhelm 40/48, In Sync 15/20 (×2), Breaking Point 4%×stacks, Concentrated Company 3%×35, Memento, Capacitor 7.5%×tier, Apex Protocol 65%×3 (disputed) |
| Amplifier | Glass Cannon 25/30, Spotter 15/20, Intimidate 36/40, Ranger 2%/4 m, Sadist/Eyeless 30/35, Ignited 25/30, Flatline 15/20, Thunder Strike 30, Head Scratcher 30/35 (headshot only), Precision Strike 20%×3, Opportunistic 10/15, Heartbreaker 1.1%×50, Hunter's Fury 20 + 5%×5, Aces & Eights 75 (headshot only), True Patriot 15, Scorpio 20, Lady Death 75, Mantis 65 (headshot only), Strega 15%×5, Eclipse backpack 30, Echo augment p (×(1+p)) |
| CHD / CHC | Killer +70/90 CHD, Strained 50/80 CHD, Vindictive 16/21 CHC+CHD, Umbra 1.2%×50 CHD, Tipping Scales 5%×50 CHD, Negotiator's 10%×10 CHD, Coyote's Mask range bands |
| HSD | Breadbasket 55%×3 / 70%×2, Naked 50, Sharpshooter +15 (Rifle/MMR), Hotshot 80 (disputed) |
| Utility | Lucky Shot mag +20/30%, Fast Hands (reload), Bullet King (no reload), Umbra +0.4%×50 RoF |

**Not modeled in 2.0.** These are listed in `Docs/DamageModel.md` as known gaps:
- Headshot converters: Determined, First Blood, Iron Will.
- Boiling Point's split crit chance.
- Negotiator's damage spreading to other enemies.
- Status effect and skill damage.
- Range falloff.
- PvP damage.
- The "Prototype caps reduced in Raids" content mode.

**Follow-up idea:** individual weapon presets (base damage, RPM, magazine, reload, HSD), imported
from `div2hub/game-data` `weapons/*.csv`. That data is CC-BY-4.0, so the Intel screen needs an
attribution line.

## Sources

**Official Ubisoft.** Values and patch changes; Ubisoft has never published the formula itself.
- Red Horizon gear PDF, 24 Aug 2026: https://ubi.li/4Yvr2 ; news post, 26 Aug 2026:
  https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/4mrYiFPIyKpzpoqshDQk80/the-division-2-red-horizon
- Red Horizon PTS dev notes, 21 Aug 2026:
  https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/1bxX2xFH9oRij6ylkyY1yZ/red-horizon-pts-developer-notes
- Y8S3.2 notes, 13 Oct 2026 (Rifle CHD 34%, HSD 80%):
  https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/7uzKuy4iB0MtOJfsXAr3TO/tuy8s32-red-moon-unleashed-creator-collaboration-escalation-updates-more ;
  gear PDF: https://ubi.li/SlCDg
- Spearfall PTS notes, 12 Nov 2026 (not live yet):
  https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/1wrUJ1HzY6BF8zzO4AMhJ3/spearfall-pts-patch-notes
- Echoes of Central Park, 13 Oct 2026:
  https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/2o0p19fLQGze5j7h3iEXTN/the-division-2-echoes-of-central-park-showcase-everything-you-need-to-know
- Expertise annex, 30 Nov 2021:
  https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/3Eqa62fOd4sDI1hqjSVdI2/intelligence-annex-expertise
- TU8 patch notes, Mar 2020 (Damage to Elites removed):
  https://devtrackers.gg/the-division/p/af52c147-the-division-2-title-update-8-warlords-of-new-york-patch-notes

**Community formula derivations** (the basis for the bucket model)
- Vikeman45, "Weapon Damage 101: Bullet Damage", r/thedivision, 2020-05-12, confirmed for TU12.1:
  https://www.reddit.com/r/thedivision/comments/gi0uel/
- Vikeman45, "Understanding Weapon Reload", 2025-02-02, TU22:
  https://www.reddit.com/r/thedivision/comments/1ifnayx/
- Vikeman45, NPC health and armor values, 2020-03-04: https://www.reddit.com/r/thedivision/comments/fd68dw/
- Speedrun Discord formula, quoted 2022-07-26: https://www.reddit.com/r/thedivision/comments/w8o11t/
- MeinMMO damage equation, 2020-04-25:
  https://mein-mmo.de/the-division-2-attribute-erklaert-schadens-gleichung/
- Hutchler, "How To Calculate Damage In The Division 2", 2023-03-27:
  https://www.youtube.com/watch?v=nzEqgWOGezQ
- Division 2 Gear Spreadsheet, the official Discord's #build-advice sheet, changelog through
  TU30 (Aug 2026). Talent bucket groups and the sustained DPS formula:
  https://docs.google.com/spreadsheets/d/1nrPBmOrtpkEW1j5fbcRT7L-AXgsGOqMqxXoVtopsiGM/

**Data**
- div2hub/game-data, CC-BY-4.0, updated 2026-11-27. Talents, sets, brands, exotics, attribute
  ranges, weapon base stats: https://github.com/div2hub/game-data
- shd.gg Prototype rolls and augments, 2026: https://shd.gg/prototype

**Validation reference**
- djtickle DPS & Build Calculator, v469, Red Horizon Y8S3, beta, cites no sources. Used in
  step 9 to compare numbers. Calculator: https://djtickle.com/calculator ; explainer:
  https://djtickle.com/how-division-2-damage-is-calculated

**Lower confidence** (used only to cross-check)
- mx-division-builds, 2020 data: https://github.com/mxswat/mx-division-builds
- itemlevel.net and grindout.com expertise and weapon guides, 2026
- raigulus patch summaries
- LFCarry Apex Protocol (a boost-seller site)

## Architecture

**Project:** XcodeGen `project.yml` with `type: syncedFolder` sources. Commit the generated
`.xcodeproj` so the repo opens without XcodeGen.
- **All targets:** Swift 6, iOS 18.0, iPhone only (adding iPad can't be undone, so it stays out
  of 2.0).
- **App target:** `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY`.
- **Version:** 1.1.0, build 11 (minor bump from the released 1.0.5 (10), per user request).
- **`Config/Info.plist`:** outside the synced folder. Drop `armv7`, add the `UILaunchScreen`
  dictionary, keep `CFBundleDisplayName = DPS`.

```
project.yml, Config/Info.plist, .github/workflows/ci.yml, .swiftformat, .swiftlint.yml
Docs/DamageModel.md, Docs/reference/DPS CALCULATOR MARCOSTYLE.xlsx (moved out of the bundle)
Packages/DamageEngine/               pure Swift, iOS 18 + macOS 15 so `swift test` runs on the Mac
  Sources/DamageEngine/  WeaponClass, DamageInput, TargetProfile, DamageResult,
                         ModifierDefinition/Catalog, DamageEngine.evaluate(_:catalog:)
  Sources/DamageEngine/Resources/modifiers.json   (bundled data, versioned "gameVersion")
  Tests/DamageEngineTests/  (Swift Testing)
DPSCalculator/
  App/                 DPSCalculatorApp, AppRootView (intro → main), AppTabView
  Features/Calculator/ CalculatorStore (@Observable), CalculatorScreen, HeroReadoutView,
                       TargetSelectorView, ShotBreakdownView, TargetMatrixView, StatInputRow,
                       WeaponClassPicker, DamageBreakdownView
  Features/Modifiers/  ModifiersSheet, ModifierRow
  Features/Map/        MapScreen, WebView (WKWebView wrapper with error state + "Open in Safari")
  Features/Intel/      IntelScreen (disclaimer, refreshed links, sound/video toggles, version)
  Media/               BackgroundVideoController (AVQueuePlayer + AVPlayerLooper), VideoBackdrop
                       (UIViewRepresentable, AVPlayerLayer), VideoRotation, AudioService
  Persistence/         CalculatorStateStore (versioned JSON in UserDefaults), AppSettings
  DesignSystem/        Theme, Typography, HUDSurface, ChamferedRectangle, HUDBrackets, HUDChip,
                       NumericParsing
  Resources/           Assets.xcassets, Localizable.xcstrings (en+de), PrivacyInfo.xcprivacy,
                       Fonts/, Media/
DPSCalculatorTests/    (Swift Testing)
```

**Delete:** `Pods/`, `Podfile*`, `Division2FanApp.xcworkspace`, the old `.xcodeproj`, all XIBs and
old Swift sources, `LaunchScreen.storyboard`, `.travis.yml`, `Division2FanAppTests/`.
- Move assets, fonts and media with `git mv`, renaming `Borda Light.ttf` to `Borda-Light.ttf` to
  match `UIAppFonts`.
- Drop the unused `image-background-stone` (2.9 MB).
- Before deleting the old project, migrate the strings with Xcode's "Migrate to String Catalog"
  and check the font PostScript names with `mdls`. The old code uses `Borda-Regular3/4`.

**App behavior carried over**
- **UserDefaults:** keep the key `recentVideo` (same raw names) so the video rotation continues for
  existing users.
- **Cold start (user request, replaces the SHD-logo intro):** the Calculator tab shows only the
  lightly dimmed video for 3 seconds, then the panels fade and slide in, staggered. A tap skips
  it; Reduce Motion, VoiceOver or a disabled video show the content at once.
- **Video:** muted, looping, rotating per launch, paused in the background and when Reduce Motion
  is on. Set `preventsDisplaySleepDuringVideoPlayback = false`.
- **Audio:** soundtrack at 0.2 in an `.ambient` session. Play the loot sound when a weapon preset
  is applied.
- **Navigation:** a `TabView` with Calculator, ISAC Map and Intel replaces the floating-window
  menu. Each tab gets its own `NavigationStack`, with the video as a shared backdrop under
  transparent containers.
- **Saving:** inputs, selected modifiers and the selected target are saved, which the old app
  didn't do. Unreadable state is **logged** and reset to the defaults (no silent fallback);
  unknown modifier ids are dropped with a log line.

## UI design ("premium SHD", readability first)

**Why it changes.** The old UI put orange text directly on a blurred, moving video, so contrast
changed with every frame.

**Rules**
1. **No text sits directly on video or blur.** All text goes on solid dark panels.
2. **Body text is white, not orange.** Orange is reserved for accents.
3. **Bold type throughout.**
4. **Glass only for controls.** Tab bar, toolbar, chips and sheet chrome get glass; content
   panels do not. This follows Apple's own Liquid Glass guidance.

**Video backdrop**
- The video stays, but dimmed: a black overlay of at least 60%, plus a gradient that darkens
  toward the bottom, plus slight desaturation. It becomes atmosphere rather than something you
  read against.
- The Intel screen has a toggle to turn the video off.

**Colors**
- **Panels:** near-black `#0E0F12` at 92% opacity, so the video barely shows through. With
  Increase Contrast or Reduce Transparency on, panels are fully opaque.
- **Text:** primary pure white `#FFFFFF`; secondary white at 78% (not 60%); never below that.
- **Brand orange `#ED7333`:** used for accent bars, hairlines, focus rings, the selected chip
  (filled orange with **black bold** label, 7.1:1) and the hero DPS number. Orange is used as a
  text color only at 28 pt or larger, bold, on a solid panel (7.1:1 on black).
- **Never:** white on orange (3:1).
- **Target accents:** armor cyan `#4FC3F7`, health red `#FF5A5F` (brightened for contrast).
  Each is always paired with an icon and a label, never color alone.

**Contrast targets (WCAG)**
- Body and label text: at least 7:1 against its panel (AAA).
- Large numbers: at least 4.5:1.
- Measured against the panel color alone; the panels are opaque enough that the video doesn't
  shift the result.

**Type: bolder everywhere**
- **Borda** (fonts already in the repo):
  - `Borda-ExtraBold` for screen titles and section headers (uppercase, tracking 1).
  - `Borda-Bold` for labels and body.
  - Regular and Light Borda are not used for text.
- **Numbers:** SF Pro `.bold`, with `.monospacedDigit()`. The hero DPS uses `.black` weight at
  44 pt and up, with `.contentTransition(.numericText())`.
- **Sizes:** at least semibold everywhere; body 17 pt; captions no smaller than 13 pt.
- **Dynamic Type:** all sizes use `Font.custom(_:size:relativeTo:)` so they scale.

**Shapes:** `ChamferedRectangle` panels (cut corners) with a 1 pt orange hairline (2 pt with
Increase Contrast), `HUDBrackets` corner markers, 4–32 pt spacing scale.

**Surfaces:** two modifiers.
- `.hudPanel()`: the solid content panel described above, for all text and numbers.
- `.hudGlass()`: controls only.
  - iOS 26: `glassEffect(.regular.tint(.black.opacity(0.55)))` with bold white or black labels,
    `GlassEffectContainer` and `glassEffectID` morphing for chips, `.glassProminent` buttons
    tinted orange with black labels.
  - Below iOS 26: a dark `.regularMaterial` plus a hairline.
  - Reduce Transparency: solid.

**Calculator screen**
- **Hero panel:** sustained DPS as a large number that rolls when it changes, with burst DPS and
  the target name underneath.
- **Target selector chips:** Armor|Health, In|Out of cover, Mixed.
- **Hit breakdown:** a 2×2 grid (body / crit body / head / crit head) with relative bars.
- **All targets:** an expandable matrix.
- **Damage breakdown:** each bucket's multiplier as a small waterfall, so users see what drives
  their DPS.
- **Input groups:**
  - WEAPON: class picker, card damage, RPM, magazine, reload.
  - CRITS: CHC, CHD, HSD.
  - BONUSES: DtA, DtH, DtTOC, TWD, and an optional "WD on card".
  - SCENARIO: headshot rate, armor share, out-of-cover share.
  - Each row has a text field and, where the range is bounded, a slider.
- **Keyboard:** `@FocusState` with Previous/Next/Done, and a "live DPS" pill above the keyboard.
  The pill is a solid panel, since it carries text.
- **Toolbar:** Modifiers (with a count badge) and Reset (with confirmation).

**Modifiers sheet** (medium and large detents, searchable)
- Grouped by talents, gear sets, exotics, specialization and watch.
- Each row has a toggle, an ADD/TWD/AMP badge, a stacks slider and a live "+x% DPS" preview.
- A "Data: TU30" footer.

**Number entry:** fields keep their own text and parse it for the current language,
accepting both `,` and `.` because the German keypad has a comma. They don't use
`TextField(value:format:)`.

**Feel and accessibility**
- **Haptics:** `.sensoryFeedback` with `.selection`, `.impact(.light)` and `.success`.
- **VoiceOver:** the hero panel reads as one element; the video is hidden.
- **Large text:** grids collapse to one column at accessibility sizes.
- **Reduce Motion:** no rolling numbers and a short intro.

## Implementation steps

Each step ends with a check, run through `xcsift`.

1. **Bootstrap**
   - Do: check out the repo into the existing folder. The folder already holds
     `MODERNIZATION_PLAN.md`, so `git clone … .` would fail; use `git init`,
     `git remote add origin …`, `git fetch`, then
     `git switch -c feature/swiftui-modernization origin/master`. Move the plan to
     `Docs/MODERNIZATION_PLAN.md`.
   - Then: migrate strings, check fonts, delete the old project, `git mv` assets, write
     `project.yml`, set up the empty engine package, add CI and lint configs.
   - Check: `xcodegen generate`, then `xcodebuild build … | xcsift -f toon -E`; a simulator
     screenshot shows Borda loaded.
2. **Damage engine**
   - Do: write the types, `evaluate`, `modifiers.json` and `Docs/DamageModel.md`.
     - `Docs/DamageModel.md` holds the formula, the bucket table, the open questions and the
       Sources list above.
     - Each catalog entry's `sourceId` points into that list.
     - The Intel screen gets a "Formula & data sources" section that links them.
   - Check: `swift test --package-path Packages/DamageEngine | xcsift -f toon -E`. The tests
     cover:
     - each bucket on its own;
     - crit and headshot adding together;
     - the CHC cap and its override;
     - DtA and DtH never applying together;
     - burst versus sustained DPS against a hand-calculated example and the spreadsheet's ACR
       example;
     - conditional WD rescaling;
     - stacks clamped to the maximum;
     - every catalog entry decoding, with a valid bucket, en and de names and `maxStacks ≥ 1`.
3. **Design system**
   - Do: tokens, `.hudPanel()` / `.hudGlass()` and a preview gallery.
   - Check: screenshots on the iOS 26 and iOS 18 simulators. `ThemeContrastTests` computes the
     WCAG ratio for every text/background token pair and fails below the targets: 7:1 for
     text, 4.5:1 for large numbers.
4. **Shell and media**
   - Do: intro, tabs, video rotation, audio.
   - Check: unit test for `VideoRotation`; three launches show three different videos; the
     soundtrack mixes with Music; auto-lock still works.
5. **Calculator**
   - Do: the store, saving, number parsing and the screen.
   - Check: store, saving and parsing tests, including `de_DE`; screenshots on the
     iPhone 17 Pro.
6. **Modifiers sheet and weapon presets**
   - Check: toggling modifiers changes DPS by the amount the tests predict.
7. **Map and Intel**
   - Do: refresh the links (Uplay → Ubisoft Store, Twitter → X, http → https, check the podcast
     links).
   - Check: the map loads, or shows its error state if the site blocks it.
8. **Polish**
   - Check: Dynamic Type at the largest size via `simctl ui booted content_size`, Reduce Motion,
     Reduce Transparency and Increase Contrast, and a VoiceOver pass with the
     `ios-accessibility` agent.
   - Readability check:
     - Take screenshots over the brightest frame of each of the 3 videos, since the daylight
       "streets" clip is the worst case.
     - Run Accessibility Inspector's color-contrast audit; no text may fail.
     - Look at it at arm's length on a real device.
9. **Cross-check against djtickle's calculator** (required before release)
   - **Reference:** https://djtickle.com/calculator (v469, "Red Horizon Y8S3" at time of
     planning). It takes the same input we do: the weapon damage from the in-game Weapon Stats
     page. It has fields for crit chance, crit damage, headshot damage, damage to armor, damage
     to health, out of cover, total weapon damage, all weapon damage and amplified damage, plus
     RPM, magazine, reload and headshot rate. It shows damage per hit vs armor and vs health,
     burst DPS and sustained DPS.
   - **Scenarios:** defined in `Docs/Validation.md`; each one tests one part of the formula.

     | # | Scenario | What it tests |
     |---|---|---|
     | S1 | Plain AR, no talents, vs armor and vs health | Base, DtA/DtH |
     | S2 | Crit build with crit chance 70% | 60% cap, crit damage |
     | S3 | S2 with Redline on | 85% cap |
     | S4 | MMR at 100% headshot rate | Headshot damage, crit + headshot adding together |
     | S5 | Shotgun vs armor | Damage to armor; pellets |
     | S6 | LMG out of cover | Out-of-cover damage |
     | S7 | Vigilance + Composure | Total weapon damage as its own multiplier |
     | S8 | Glass Cannon + Spotter | Amplifiers multiplying with each other |
     | S9 | Striker at 100 stacks | Disputed bucket |
     | S10 | Same weapon, three magazine/reload combos | Sustained DPS |

   - **Running it:**
     - In djtickle, set accuracy to 100% and match the headshot rate.
     - Results only appear in a browser, so drive the page with the `claude-in-chrome` skill
       (or enter values by hand).
     - Save each scenario's djtickle "Copy build link" in `Docs/Validation.md` so it can be
       rerun after game patches.
   - **Pass/fail:**
     - Damage per hit must match within ±0.5%.
     - Burst DPS may differ by definition. djtickle's "one magazine" burst may count time to
       empty as (mag−1)×60/RPM. Align or document that, don't chase it.
   - **Every mismatch is sorted into one of three cases and written down:**
     - (a) Our bug: fix it and add a test.
     - (b) The two models differ, e.g. which bucket Striker or total weapon damage belongs in:
       record it in `Docs/DamageModel.md` and consider a setting.
     - (c) Likely a djtickle error: note it.
   - djtickle is in beta and cites no sources, so a match is a sanity check, not proof. Also
     check against the Gear Spreadsheet's ACR sustained DPS example (about 377.6k). If you can,
     spot-check S7 and S9 in-game with real hit numbers.
   - **Result:** freeze the matched numbers as `GoldenScenarioTests.swift` in the engine
     package. A fixture file `djtickle-v469.json` records the calculator version and date. No
     release until every scenario matches or its difference is explained in the docs.
10. **Wrap-up**
   - Do: README with new screenshots, update `.gitignore`, review the full diff in a fresh
     subagent against the global rules.
   - Optional, only if wanted: re-encode the three videos to HEVC 1080p without audio, about
     204 MB down to about 60 MB. Same footage; skip it to keep the original files.

## Verification (end to end)
- `swift test --package-path Packages/DamageEngine | xcsift -f toon -E`: engine formula tests
  pass.
- `xcodebuild test -project DPSCalculator.xcodeproj -scheme DPSCalculator -destination 'platform=iOS Simulator,name=iPhone 17 Pro' | xcsift -f toon -E`:
  app and store tests pass.
- Manually in the simulator:
  - The intro fades into the calculator, and the video changes on each launch.
  - Entering the old example values (5000 / 30 / 80 / 110 / 10 / 8 / 5 / 650) gives the
    hand-checked values in `Docs/DamageModel.md`.
  - Turning on Glass Cannon raises every number by exactly 25%.
  - The German locale accepts "12,5".
- The CI workflow runs the same two commands on `macos-26`.
- **Comparison with djtickle (step 9):** every scenario S1–S10 matches djtickle.com/calculator
  within ±0.5% per hit, or the reason for the difference is written down. The golden tests lock
  in the result.
- **Readability:** `ThemeContrastTests` pass. Accessibility Inspector's contrast audit is clean
  on Calculator, Modifiers and Intel, over all three videos.

## Risks
- **Bucket assignments may be wrong.** They are community-derived. They live in JSON with a
  `confidence` field, so a fix is a data change, not a code change.
- **Glass over a playing video costs performance.** Glass is now limited to controls; content
  sits on solid panels, which cost little. Measure on a real device anyway.
- **djtickle may change.** It updates often (v469 at planning time). The fixture records
  version and date. Rerun the saved build links after each game patch, rather than treating
  old numbers as permanent truth.
- **App Store submission:** Apple will likely require the iOS 27 SDK by spring 2027, so
  release 2.0 before then or move to Xcode 27.
- **Licensing:** the Borda fonts and the gameplay footage are already in the public repo. Keep
  the Ubisoft disclaimer, and point out the font license question to the user.

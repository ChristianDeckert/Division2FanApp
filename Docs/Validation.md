# Validation against djtickle's calculator

Required before a release: every scenario below must match
[djtickle's DPS & Build Calculator](https://djtickle.com/calculator) within ±0.5 % per hit, or the
difference must be explained here. djtickle is in beta and cites no sources, so a match is a
sanity check, not proof. The scenarios also live in code:
`Packages/DamageEngine/Tests/DamageEngineTests/ValidationScenarioTests.swift`.

**Status: our values recorded; djtickle values pending.** djtickle renders its results with
JavaScript, so the comparison needs a real browser (manual entry, or a browser-automation run).

## How to run a scenario

1. Open https://djtickle.com/calculator. Note the calculator version (v469 when this was written).
2. Weapon: any gun of the scenario's class. Enter the scenario's values in the Weapon Stats
   fields — Weapon Damage, Crit Chance, Crit Damage, Headshot Damage, Armor Damage, Health
   Damage, RPM, Mag Size, Reload Time — and the out-of-cover value.
3. Set accuracy to 100 % and the headshot rate to the scenario's value. No gear set, talent or
   exotic unless the scenario lists one.
4. Read "Damage per hit vs Armor / vs Health", Burst DPS and Sustain DPS.
5. Use "Copy build link" and paste the link into the table.
6. Put djtickle's numbers into `ValidationScenario.all` (`djtickle:` field). The test then
   asserts ±0.5 %.

## Classifying a mismatch

- **Our bug** — fix the engine, add a test.
- **Model difference** (e.g. which bucket Striker or total weapon damage belongs to) — document it
  in [DamageModel.md](DamageModel.md); consider a setting.
- **Likely djtickle error** — note it here with the reasoning.

Burst DPS may differ by definition: djtickle's "one magazine" burst may count the time to empty
a magazine as `(mag − 1) × 60 / RPM`. Align or document; don't chase it.

## Scenarios

Shared AR build (`baseAR`): weapon damage 80,000 · 650 RPM · 30 rounds · 1.91 s reload · crit
chance 30 % · crit damage 80 % · headshot damage 110 % · damage to armor 6 % · damage to health
21 % · out of cover 10 % · headshot rate 0 %.

| # | Build | Target | Ours: hit vs armor | Ours: hit vs health | Ours: burst | Ours: sustained | djtickle | Link |
|---|---|---|---|---|---|---|---|---|
| S1 | baseAR | health, in cover | 84,800 | 96,800 | 1,300,347 | 769,562 | pending | — |
| S2 | baseAR, crit chance 70 % (capped at 60) | health, in cover | 84,800 | 96,800 | 1,552,027 | 918,510 | pending | — |
| S3 | S2 + Redline (cap 85 %) | health, in cover | 84,800 | 96,800 | 1,635,920 | 968,159 | pending | — |
| S4 | MMR 400,000 · 60 RPM · 7 rounds · 3.98 s · CHC 20 · CHD 60 · HSD 171 · DtA 6 · 100 % headshots | armor, in cover | 424,000 | 400,000 | 1,199,920 | 764,976 | pending | — |
| S5 | Shotgun 150,000 · 160 RPM · 7 rounds · 3.34 s · CHC 15 · CHD 50 · HSD 45 · DtA 18 | armor, in cover | 177,000 | 150,000 | 507,400 | 223,290 | pending | — |
| S6 | LMG 70,000 · 700 RPM · 100 rounds · 3.85 s · CHC 25 · CHD 60 · HSD 65 · DtA 6 · DtTOC 22 | health, out of cover | 90,524 | 85,400 | 1,145,783 | 790,650 | pending | — |
| S7 | baseAR + Vigilance + Composure | health, in cover | 118,720 | 135,520 | 1,820,485 | 1,077,387 | pending | — |
| S8 | baseAR + Glass Cannon + Spotter | health, in cover | 121,900 | 139,150 | 1,869,248 | 1,106,246 | pending | — |
| S9 | baseAR + Striker's Gamble 100 stacks | health, in cover | 139,920 | 159,720 | 2,145,572 | 1,269,778 | pending | — |
| S10a | baseAR | health, in cover | — | — | 1,300,347 | 769,562 | pending | — |
| S10b | baseAR, 45 rounds, 2.5 s | health, in cover | — | — | 1,300,347 | 811,777 | pending | — |
| S10c | baseAR, 60 rounds, 3.5 s | health, in cover | — | — | 1,300,347 | 796,808 | pending | — |

"Hit vs armor/health" is a body shot without crit, matching djtickle's per-hit display. S5 shows
the full shell; djtickle also shows a single pellet in brackets.

## Additional cross-checks

- Gear Spreadsheet (official Discord #build-advice): its ACR example lists a sustained DPS of
  about 377.6k. Enter the sheet's ACR inputs and compare. Pending.
- If possible, spot-check S7 (total weapon damage) and S9 (Striker) in game with real hit
  numbers against a target dummy; these are the two disputed buckets.

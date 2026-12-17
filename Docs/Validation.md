# Validation against djtickle's calculator

Required before a release: every scenario below must match
[djtickle's DPS & Build Calculator](https://djtickle.com/calculator) within ±0.5 % per hit, or the
difference must be explained here. djtickle is in beta and cites no sources, so a match is a
sanity check, not proof. The scenarios also live in code:
`Packages/DamageEngine/Tests/DamageEngineTests/ValidationScenarioTests.swift`.

**Status: done on 2026-12-16 (S1–S10) and 2026-12-17 (Deadeye and Vanguard) against djtickle
v473 ("Red Horizon, Year 8, Season 3").** All scenarios match within ±0.5 % (plus djtickle's
display rounding above 1M). S3 matches since the Redline toggle was aligned with djtickle (see
below). `ValidationScenarioTests` asserts every value.

## How a scenario was run

djtickle computes on its server behind a Cloudflare bot check, so the scenarios were run in a
normal Chrome session (driven with the Claude in Chrome extension), not headless.

1. Open https://djtickle.com/calculator and note the calculator version.
2. Pick the weapon class and a gun of that class (ACR, Adrestia for the MMR, ACS-12 for the
   shotgun, Black Market M60 E6 for the LMG). Every stat is entered directly, so the gun choice
   doesn't matter — except for weapon damage bonuses such as Deadeye's: djtickle derives the
   weapon damage pool from the gun's base damage (see "Overdrive events" below).
3. Fill the Weapon Stats fields: Weapon Damage, Crit Chance, Crit Damage, Headshot Damage, Armor
   Damage, Health Damage, Reload Time, Mag Size, RPM. No talents, sets or exotics unless listed.
4. A fresh djtickle build starts with Echo total 21 %, extra out-of-cover damage 22 %, Fox's
   Prayer 8 % and the Close & Personal talent: set them to 0 / None. The headshot-rate slider is
   shared by all of djtickle's build slots.
5. Untick "Target is out of cover" for in-cover targets. djtickle takes out-of-cover damage only
   from the gun attribute, Fox's Prayer or the extra "OOC %" field; S6 uses the extra field.
6. Set accuracy to 100 % and the headshot rate to the scenario's value.
7. Read "Damage per hit vs Armor / vs Health" (body shot), Burst DPS and Sustain DPS.
8. Put the numbers into `ValidationScenario.all`; the test asserts ±0.5 %.

djtickle shows values of 1M and more rounded to 0.01M ("1.30M"); the test allows for that.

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

| # | Build | Target | Hit vs armor (ours / djtickle) | Hit vs health | Burst DPS | Sustained DPS | Result |
|---|---|---|---|---|---|---|---|
| S1 | baseAR | health, in cover | 84,800 / 84,800 | 96,800 / 96,800 | 1,300,347 / 1.30M | 769,562 / 769,562 | match |
| S2 | baseAR, crit chance 70 % (capped at 60) | health, in cover | 84,800 / 84,800 | 96,800 / 96,800 | 1,552,027 / 1.55M | 918,510 / 918,510 | match |
| S3 | S2 + Redline overdrive | health, in cover | 84,800 / 84,800 | 96,800 / 96,800 | 2,207,443 / 2.21M | 1,531,434 / 1.53M | match (after alignment) |
| S4 | MMR 400,000 · 60 RPM · 7 rounds · 3.98 s · CHC 20 · CHD 60 · HSD 171 · DtA 6 · 100 % headshots | armor, in cover | 424,000 / 424,000 | 400,000 / 400,000 | 1,199,920 / 1.20M | 764,976 / 764,976 | match |
| S5 | Shotgun 150,000 · 160 RPM · 7 rounds · 3.34 s · CHC 15 · CHD 50 · HSD 45 · DtA 18 | armor, in cover | 177,000 / 177,000 | 150,000 / 150,000 | 507,400 / 507,400 | 223,290 / 223,290 | match |
| S6 | LMG 70,000 · 700 RPM · 100 rounds · 3.85 s · CHC 25 · CHD 60 · HSD 65 · DtA 6 · DtTOC 22 | health, out of cover | 90,524 / 90,524 | 85,400 / 85,400 | 1,145,783 / 1.15M | 790,650 / 790,650 | match |
| S7 | baseAR + Vigilance + Composure ¹ | health, in cover | 118,720 / 118,720 | 135,520 / 135,520 | 1,820,485 / 1.82M | 1,077,387 / 1.08M | match |
| S8 | baseAR + Glass Cannon + Spotter ² | health, in cover | 121,900 / 121,900 | 139,150 / 139,150 | 1,869,248 / 1.87M | 1,106,246 / 1.11M | match |
| S9 | baseAR + Striker's Gamble 100 stacks | health, in cover | 139,920 / 139,920 | 159,720 / 159,720 | 2,145,572 / 2.15M | 1,269,778 / 1.27M | match |
| S10a | baseAR | health, in cover | — | — | 1,300,347 / 1.30M | 769,562 / 769,562 | match |
| S10b | baseAR, 45 rounds, 2.5 s | health, in cover | — | — | 1,300,347 / 1.30M | 811,777 / 811,777 | match |
| S10c | baseAR, 60 rounds, 3.5 s | health, in cover | — | — | 1,300,347 / 1.30M | 796,808 / 796,808 | match |

¹ Vigilance and Composure are both backpack talents, so djtickle offers only one: S7 used
Vigilance plus 15 % in its extra "Total WD %" field. ² Glass Cannon and Spotter are both chest
talents: S8 used Glass Cannon plus 15 % in the extra "Amplified %" field.

Also confirmed: crit headshots are `body × (1 + CHD + HSD)` in djtickle too (S1 crit head
280,720 = 96,800 × 2.9), and Striker's Gamble at 100 stacks is a ×1.65 factor in both.

### Overdrive events: Deadeye and Vanguard

Event options in djtickle v473: None; Redline (+25 % crit chance, +50 % crit damage, crit cap
85 %, +25 % magazine size and reload speed); Deadeye (+60 % headshot damage, +30 % weapon
damage); Vanguard (+50 % reload speed); Tech (skill damage only, no weapon DPS change). All are
applied on top of the entered stats, as in our model. Tech is not offered in the app because it
doesn't change weapon DPS.

| # | Build | Target | Hit vs armor (ours / djtickle) | Hit vs health | Burst DPS | Sustained DPS | Result |
|---|---|---|---|---|---|---|---|
| D1 | baseAR, ACR card bonus ³ + Deadeye | health, in cover | 103,529 / 103,529 | 118,180 / 118,179 | 1,587,546 / 1.59M | 939,531 / 939,529 | match |
| D1b | baseAR, AK-M card bonus ³ + Deadeye | health, in cover | 106,162 / 106,162 | 121,185 / 121,185 | — | 963,420 / 963,420 | match |
| D2 | D1 at 50 % headshots | health, in cover | 103,529 / 103,529 | 118,180 / 118,179 | 2,675,783 / 2.68M | 1,583,564 / 1.58M | match |
| D4 | D1 + 15 % weapon damage ⁴ | health, in cover | 112,894 / 112,894 | 128,869 / 128,869 | 1,731,146 / 1.73M | 1,024,515 / 1.02M | match |
| D4b | D1 + 15 % total weapon damage | health, in cover | 119,059 / 119,058 | 135,907 / 135,906 | 1,825,678 / 1.83M | 1,080,460 / 1.08M | match |
| V1 | baseAR + Vanguard | health, in cover | 84,800 / 84,800 | 96,800 / 96,800 | 1,300,347 / 1.30M | 890,761 / 890,761 | match |
| V2 | S5 shotgun + Vanguard | armor, in cover | 177,000 / 177,000 | 150,000 / 150,000 | 507,400 / 507,400 | 274,529 / 274,529 | match |

³ djtickle takes the weapon damage pool as the entered damage divided by the gun's base damage:
80,000 against the ACR's 58,897 is a pool of 1.358 (+35.8 %), against the AK-M's 67,175 it is
1.191 (+19.1 %). Deadeye's +30 % joins that pool, so the hit grows by (1.358 + 0.30) / 1.358 =
×1.221 with the ACR, not ×1.30. Our engine does the same with the "weapon damage bonus on card"
input, so the scenarios enter the bonus djtickle derives. With that input left at 0, the app
gives ×1.30 and overstates Deadeye (and every conditional weapon damage talent) by up to ~6 %.
⁴ djtickle's "Extra All Weapon Damage %" field joins the same pool; the test uses In Sync (one
stack, +15 % weapon damage) for it. djtickle's "Extra Total Weapon Damage %" is a separate
multiplier (D4b = D1 × 1.15), as in our model.

Deadeye's +60 % headshot damage adds to headshot damage like a stat (crit headshot = body ×
(1 + CHD + HSD + 0.6)). Vanguard divides the reload time by 1.5 and changes nothing else.

Not run: the MMR with Deadeye. 400,000 entered against the Adrestia's 409,357 base gives djtickle
a pool below 1 (−2.3 %), which the app's card bonus field can't hold; a real Weapon Stats page
never shows less than the base damage. djtickle's separate "Global modifier" (Cleaning Up the
Streets) isn't modeled.

### S3: Redline

djtickle's Redline option applies the whole event: +25 % crit chance, +50 % crit damage, +25 %
magazine size and +25 % reload speed, and the 85 % cap. Our toggle originally only raised the
cap (1,635,920 burst / 968,159 sustained). With the bonuses entered by hand our engine already
reproduced djtickle's numbers, so the formula agreed; the toggle then applied the event bonuses
the same way, and stats are entered without them. The toggle has since become the Overdrive
event setting (Redline, Deadeye, Vanguard); S3 uses Redline.

S7 does not settle whether total weapon damage is its own multiplier: with "weapon damage bonus
on card" at 0, both models give ×1.40.

"Hit vs armor/health" is a body shot without crit, matching djtickle's per-hit display. S5 shows
the full shell; djtickle also shows a single pellet in brackets.

## Additional cross-checks

- Gear Spreadsheet (official Discord #build-advice): its ACR example lists a sustained DPS of
  about 377.6k. Enter the sheet's ACR inputs and compare. Pending.
- If possible, spot-check S7 (total weapon damage) and S9 (Striker) in game with real hit
  numbers against a target dummy; these are the two disputed buckets.

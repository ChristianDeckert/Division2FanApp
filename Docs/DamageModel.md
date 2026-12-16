# Damage model

How the DPS Calculator computes weapon damage, which bonuses go into which bucket, what is still
uncertain, and where every number comes from. Ubisoft has never published the formula; this is
the community model, unchanged in structure from Title Update 8 (Warlords of New York, March
2020) through Year 8 Season 3 (Red Horizon, 2026).

Engine: `Packages/DamageEngine/Sources/DamageEngine/DamageEngine.swift`.
Modifier data: `Packages/DamageEngine/Sources/DamageEngine/Resources/modifiers.json`.

## What changed since the 2019 app

| 2019 app | Current game |
|---|---|
| Every bonus multiplied separately | Bonuses add up inside shared buckets; only amplifiers multiply on their own |
| Crit damage × headshot damage | Crit and headshot damage **add**: a crit headshot gets `1 + CHD + HSD` |
| Armor and health damage both applied | One per hit: damage to armor while the armor bar is up, damage to health after |
| "Damage to elites" | Removed in TU8 |
| — | New: total weapon damage, amplified damage, damage to target out of cover, Expertise |

## Inputs

All percentages are percent points and are the **totals from the in-game Weapon Stats page,
read outside of combat**:

- *Weapon damage* is the large number on the stats page. It already contains the whole additive
  weapon damage pool: red cores, the weapon-type core, brands, Expertise, specialization, watch,
  and always-on talents such as Unhinged or Capacitor.
- *Crit damage* already contains the 25 % base, *headshot damage* the weapon's built-in bonus.
- Effects that only apply in combat — talents, gear-set 4-piece bonuses, exotics — are switched
  on in the Modifiers sheet and are **not** part of the stats page values. Brand and gear-set
  2/3-piece bonuses are, so they are not modifiers.
- *Accuracy* (Fight scenario, default 100 %) is the share of shots that hit.

## Formula

Per hit:

```
hit = weaponDamage
    × (100 + WD_card + WD_conditional) / (100 + WD_card)
    × (1 + TWD)
    × Π (1 + amplifier_i)
    × (1 + CHD·isCrit + HSD·isHeadshot)
    × (1 + (target has armor ? DtA : DtH))
    × (1 + DtTOC·isOutOfCover)
```

- `WD_card` is the weapon damage pool already baked into the card number ("Weapon damage bonus on
  card" input). Conditional weapon damage talents (Optimist, Close & Personal, …) join that pool,
  so they are rescaled against it rather than multiplied on top. With `WD_card = 0` the factor
  is simply `1 + WD_conditional`.
- `TWD` sums every total weapon damage source (Vigilance, Composure, Focus, Obliterate, …).
  Setting *Total weapon damage as its own multiplier* (default on) — when off, TWD is added to
  the weapon damage pool instead.
- Every amplified source is its own factor. Stacks of one source add linearly (TU16).

Average hit, with crit chance `c = min(CHC, cap)` and headshot rate `h`:

```
avg = (1−c)(1−h)·body + c(1−h)·critBody + (1−c)h·head + c·h·critHead
```

This equals `body × (1 + c·CHD + h·HSD)` when nothing is conditional, and stays exact for
conditional effects (e.g. Mantis amplifies headshots only). The crit chance cap is 60 %.

### Overdrive events

The *Overdrive event* setting applies the whole event on top of the entered stats, as
djtickle's calculator does, so stats are entered without the event bonuses. Whether the in-game
Weapon Stats page shows them during the event is not documented.

| Event | Bonuses |
|---|---|
| Redline | +25 % crit chance, +50 % crit damage, +25 % magazine size, +25 % reload speed, crit chance cap 85 % |
| Deadeye | +60 % headshot damage, +30 % weapon damage |
| Vanguard | +50 % reload speed |

The bonuses count like unconditional modifiers in their buckets. Deadeye's +30 % weapon damage
therefore joins `WD_conditional` and is rescaled against `WD_card` like Optimist.

### Damage per second and magazine

With accuracy `a` (share of shots that hit) and the effective magazine `mag`:

```
burstDPS       = avg × a × RPM / 60
timeToEmpty    = mag × 60 / RPM
magazineDamage = mag × avg × a
sustainedDPS   = magazineDamage / (timeToEmpty + reload)
```

Accuracy only scales DPS and magazine damage; the per-hit values and the average hit are the
damage of a shot that hits.

Rate of fire, magazine and reload speed modifiers scale the entered values
(`RPM × (1 + RoF)`, `reload / (1 + reload speed)`). The effective magazine also counts magazine
refills: when each shot has a chance `p` to put 2 rounds back (Paradox), a shot uses `1 − 2p`
rounds on average, so

```
mag = magazineSize × (1 + mag%) / (1 − 2p)
```

`mag` is an average and can be fractional (37.5 rounds for 30 with Redline). The refill chance
of every source together must stay below 50 %; `CatalogTests` checks that for the bundled data.

## Targets

Four fixed targets — armor or health, in or out of cover — plus **Mixed fight**, the
probability-weighted average using *hits on armor* (default 60 %) and *target out of cover*
(default 70 %). Each target reports body, crit body, head and crit head hits, the average hit,
burst DPS, sustained DPS and the damage of a full magazine. Time to empty is the same for every
target.

## Bucket table

| Bucket | Examples |
|---|---|
| Weapon damage (additive pool) | Red cores, weapon-type core 15 %, brand/set weapon-type bonuses, specialization, Expertise (+1 %/grade, cap 30), watch; conditional talents: Optimist, Close & Personal, Streamline, Rifleman, Overwhelm, In Sync, Pummel, Pumped Up, Concentrated Company, Breaking Point, Memento, Catalyst, Agitator, Whiplash, Apex Protocol |
| Total weapon damage | Vigilance, Composure, Focus, Obliterate, Spark, Companion, Gunslinger, Concussion, Wicked, Overwatch, Future Initiative, System Corruption, Striker's Gamble (disputed) |
| Amplified (own factor each) | Glass Cannon, Spotter, Intimidate, Ranger, Sadist, Eyeless, Ignited, Flatline, Thunder Strike, Head Scratcher, Precision Strike, Opportunistic, Technophobia, Heartbreaker, Hunter's Fury, Aces & Eights, True Patriot, Ongoing Directive, Eclipse backpack, Scorpio, Lady Death, Mantis, Strega, Sarru, Echo augment |
| Crit damage (adds with headshot damage) | 25 % base, gear, mods, watch, Rifle core 34 %, Killer, Strained, Vindictive, Tipping Scales, Umbra, Negotiator's Dilemma, Coyote's Mask |
| Headshot damage | Weapon built-in (AR 55, SMG 50, LMG 65, Rifle 80, Shotgun 45, Pistol 100, MMR 0), MMR core 111 %, Breadbasket, Naked, Hotshot (disputed) |
| Damage to armor / health | Shotgun core 12 % DtA, AR core 21 % DtH, minor rolls |
| Damage to target out of cover | LMG core 12 %, minor rolls |
| Crit chance (probability, capped) | SMG core 21 %, gear, Vindictive, Coyote's Mask |
| Magazine refill chance (per shot, 2 rounds) | Paradox augment (1.5–6 % in 0.5 % steps) |

## Weapon class presets

Choosing a class fills rate of fire, magazine and reload with the median of the regular weapons
of that class (div2hub/game-data, 2026-11-27). Built-in bonuses are shown as a hint only — they
are already part of the stats page values.

| Class | RPM | Mag | Reload (s) | 2nd core | Built-in HSD |
|---|---|---|---|---|---|
| Assault rifle | 700 | 30 | 2.17 | 21 % DtH | 55 % |
| SMG | 800 | 30 | 1.79 | 21 % CHC | 50 % |
| LMG | 700 | 100 | 3.85 | 12 % DtTOC | 65 % |
| Rifle | 320 | 20 | 2.45 | 34 % CHD (Y8S3.2, was 17 %) | 80 % (Y8S3.2, was 60 %) |
| Marksman rifle | 60 | 7 | 3.98 | 111 % HSD | 0 % |
| Shotgun | 160 | 7 | 3.34 | 12 % DtA | 45 % |
| Pistol | 330 | 10 | 1.99 | — | 100 % |

## Hand-checked reference

The old app's example build (without damage to elites): weapon damage 5,000, crit chance 30 %,
crit damage 80 %, headshot damage 110 %, damage to armor 8 %, damage to health 5 %, out of cover
10 %, 650 RPM, 30 rounds, 2.17 s reload, headshot rate 0. Target: health, in cover.

| Value | Calculation | Result |
|---|---|---|
| Body | 5,000 × 1.05 | 5,250 |
| Crit body | 5,000 × 1.80 × 1.05 | 9,450 |
| Head | 5,000 × 2.10 × 1.05 | 11,025 |
| Crit head | 5,000 × (1 + 0.80 + 1.10) × 1.05 | 15,225 |
| Average hit | 5,250 × (1 + 0.30 × 0.80) | 6,510 |
| Burst DPS | 6,510 × 650 / 60 | 70,525 |
| Sustained DPS | 30 × 6,510 / (30 × 60/650 + 2.17) | 39,540.6 |
| Full magazine | 30 × 6,510 | 195,300 |
| Time to empty | 30 × 60 / 650 | 2.77 s |

`ReferenceExampleTests.oldExampleBuild` locks these values.

## Still uncertain

| Question | Current choice | Why |
|---|---|---|
| Is total weapon damage its own multiplier? | Yes (setting) | Vikeman45, MeinMMO and djtickle say yes; some calculators fold it into weapon damage |
| Striker's Gamble: total weapon damage or amplifier? | Total weapon damage, `disputed` | Tooltip says "amplify total weapon damage"; sources disagree |
| Apex Protocol +65 % stacking | Stacks up to 3, `disputed` | New in Echoes of Central Park; not yet confirmed |
| Hotshot headshot bonus bucket | Headshot damage, `disputed` | Wording names no bucket |
| Expertise: weapon damage pool or base multiplier? | Weapon damage pool (already on the card) | Ubisoft calls it "+1 % base damage"; the Gear Spreadsheet adds it to the pool |
| Does overflow damage carry from armor into health? | Not modeled | Not documented |

## Not modeled

- Headshot converters (Determined, First Blood, Iron Will) and Boiling Point's split crit chance.
- Negotiator's Dilemma damage spreading to other marked enemies.
- Measured, Frenzy, Virtuoso, Brazen, The Ratel, Fafnir (depend on magazine position, kills or
  your status-effect stat in ways a single input cannot express).
- Status effect and skill damage, range falloff, PvP damage.
- Reduced Prototype rolls in Raids, Incursions and PvP.

## Maintaining the modifier data

`modifiers.json` is the source of truth. Each entry has an `id` (persisted in user data — never
rename), a `kind`, the official English `name`, a short `summary`, one or more `variants`
(Normal/Perfect for talents, 4-piece/+ chest/+ backpack for gear sets, each with its own
`effects` and `maxStacks`), optional `defaultStacks`, `weaponClasses`, `patch`, `sourceIDs`
pointing into the `sources` list, a `confidence` (`official`, `community`, `disputed`) and an
optional `note`. Values are percent points per stack. `CatalogTests` checks every entry.

## Sources

**Ubisoft** (values and patch changes)
- Red Horizon gear changes PDF, 2026-08-24 — https://ubi.li/4Yvr2
- Red Horizon test-server developer notes, 2026-08-21 — https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/1bxX2xFH9oRij6ylkyY1yZ/red-horizon-pts-developer-notes
- TU Y8S3.2 notes, 2026-10-13 (Rifle 34 % CHD, 80 % HSD) — https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/7uzKuy4iB0MtOJfsXAr3TO/tuy8s32-red-moon-unleashed-creator-collaboration-escalation-updates-more
- Echoes of Central Park showcase, 2026-10-13 — https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/2o0p19fLQGze5j7h3iEXTN/the-division-2-echoes-of-central-park-showcase-everything-you-need-to-know
- Intelligence Annex: Expertise, 2021-11-30 — https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/3Eqa62fOd4sDI1hqjSVdI2/intelligence-annex-expertise
- Title Update 8 patch notes, 2020-03 (damage to elites removed) — https://devtrackers.gg/the-division/p/af52c147-the-division-2-title-update-8-warlords-of-new-york-patch-notes

**Community formula derivations**
- Vikeman45, "Weapon Damage 101: Bullet Damage", 2020-05-12, confirmed for TU12.1 — https://www.reddit.com/r/thedivision/comments/gi0uel/
- Vikeman45, "Understanding Weapon Reload", 2025-02-02 — https://www.reddit.com/r/thedivision/comments/1ifnayx/
- Vikeman45, NPC health and armor values, 2020-03-04 — https://www.reddit.com/r/thedivision/comments/fd68dw/
- Speedrun Discord formula, quoted 2022-07-26 — https://www.reddit.com/r/thedivision/comments/w8o11t/
- MeinMMO, damage equation, 2020-04-25 — https://mein-mmo.de/the-division-2-attribute-erklaert-schadens-gleichung/
- Hutchler, "How To Calculate Damage In The Division 2", 2023-03-27 — https://www.youtube.com/watch?v=nzEqgWOGezQ
- Division 2 Gear Spreadsheet (official Discord #build-advice), changelog through TU30 — https://docs.google.com/spreadsheets/d/1nrPBmOrtpkEW1j5fbcRT7L-AXgsGOqMqxXoVtopsiGM/

**Data**
- div2hub/game-data, CC BY 4.0, 2026-11-27 — every talent, set, exotic and weapon value in the catalog was checked against it — https://github.com/div2hub/game-data
- shd.gg Prototype rolls and augments — https://shd.gg/prototype

**Validation reference**
- djtickle DPS & Build Calculator, v473 (Red Horizon), beta, cites no sources — https://djtickle.com/calculator — all 12 scenarios match, see [Validation.md](Validation.md)

**Lower confidence, cross-checks only**: mx-division-builds (2020 data), itemlevel.net and
grindout.com guides (2026), raigulus patch summaries, LFCarry (boost seller).

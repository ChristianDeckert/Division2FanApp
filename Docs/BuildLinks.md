# Builds, share links and djtickle import

## Build slots

The calculator keeps four builds, A to D. Each holds the inputs, the modifier selections, the
model options and an optional name; the target is shared by all of them. A slot is empty until
something in it is changed, renamed, duplicated into or imported; an empty slot shows the example
build.

Saved under the UserDefaults key `calculatorBuilds.v2` (`BuildsDocument`, version 2). On the first
launch without that key, the single state of builds 11 and 12 (`calculatorState.v1`) becomes
build A. The v1 key is left in place, so an older build still finds its state. A v2 document that
can't be read is reported and replaced by the defaults; the v1 state is not used as a fallback.

## Share links

`dpscalculator://build?d=<base64url>` (RFC 4648 §5, no padding). The payload is the JSON
`{"version": 1, "build": {name, input, selections, options}}` with sorted keys. Opening a link or
pasting it into Import build shows what it holds; nothing is saved until a slot is picked and
Import is tapped. Modifiers and guns this version doesn't know are listed and left out; a link
from a newer version (higher `version`) is refused.

## djtickle links

[djtickle's calculator](https://djtickle.com/calculator) writes its page state into the URL
fragment: `#b=<base64 of the UTF-8 JSON>` or `#z=<base64url of raw-DEFLATE-compressed JSON>`.
The app only reads the pasted text; it never contacts djtickle. The JSON is
`{m: mode, t: tab, b: {A: {…}, B: {…}}, hs: headshot rate, ac: accuracy}`; `m` and `t` are
screen state and ignored. With several builds the player picks one.

Build objects use packed keys. Values may be strings or numbers.

| Key | djtickle | Imported as |
|---|---|---|
| a | weapon class (ar, smg, lmg, rifle, mmr, shotgun, pistol) | weapon class; unknown or missing → assault rifle, noted |
| b, c, d | exotic, named, regular gun | gun from the gun list, in that order of preference; the others are noted. An exotic gun also switches on its talent; an exotic talent missing from the modifier catalog is listed |
| B | build name | build name |
| e, f, g, h, D, H, i, j, k | weapon damage, crit chance, crit damage, headshot damage, damage to armor and health, reload, magazine, RPM | the same inputs; a missing one is noted with the value used |
| S, T, U, X | extra crit chance, crit damage, headshot damage, damage to armor | added to the input (same additive pool) |
| O | extra total weapon damage | Extra total weapon damage |
| l, n, Z | gun out-of-cover attribute (on/value), extra out-of-cover | added to Damage to target out of cover |
| L, B3 (or hs, ac) | headshot rate, accuracy | the same inputs; the build's own values win |
| p, P, Q | gear set "Name (4 pieces)", set chest, set backpack | gear set with its `+ chest` / `+ backpack` variant |
| q, r · s, u · v, w · V, W | chest, backpack, weapon and second weapon talent, each with a perfect flag | talents; perfect variant where the catalog has one |
| x, y | exotic gear, Coyote's Mask range | exotic gear; Memento switches on both Memento entries |
| E, F | Echo, Paradox | on → catalog default; a number is the chance in % and becomes stacks |
| K | overdrive (none, redline, deadeye, vanguard, tech) | overdrive event; tech is noted |
| C | target is out of cover | noted: the target is picked in the calculator |
| o, R, A1, A2, A3 | out-of-cover option, extra rate of fire, magazine, reload speed, other damage | noted when set |

Anything else, every name not in the catalogs and every value that can't be read is listed under
"Not imported" in the import sheet. Modifiers that share a gear slot are switched off in the order
exotic gun, weapon talents, gear set, exotic gear, chest, backpack, and listed as well.

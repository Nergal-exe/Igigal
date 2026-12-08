# Igigal

## Unreleased
- New module **Igigal_KeySpell**: a keyboard in the new Keys tab; drag a spell, item, macro or mount onto a key to bind it, right-click to clear, with Shift / Ctrl / Alt layers (`/igitus`).

## 3.3.5
- Target finder: when you reach a spawn point and the mob is not there, the arrow moves on to the next nearest spawn point ("2/20"); after all of them it starts again.
- Target finder: no made-up distance when it cannot be measured.
- Need / Greed: the same player no longer appears twice when the name arrives in different forms (colour codes, realm suffix, letter case, accents, "You", or a WoW Forever surname such as "Aélis" and "Aélis Vane").

## 3.3.4
- Target finder: nameplates are read through the `nameplateN` tokens from `NAME_PLATE_UNIT_ADDED` (the way WoW Forever allows), so a visible mob gives the arrow its live direction.
- Target finder: mobs out of sight use the nearest spawn point from Forever QuestieDB; a spawn matching the measured distance is preferred.
- Target finder: `/bul test` diagnostics; secret values are skipped safely.
- Friendly nameplates are no longer switched on during a search.

## 3.3.0
- New module **Igigal_Inventory**: bags, bank, mail, account bank and alts; "Where are the reagents?" panel next to the profession window; item tooltip lines.

## 3.2.2
- English is the default language; new eye icon.
- Target finder: one-click Search that targets and marks; close with X or right-click; watch list X and Clear.
- Crafting: Fishing removed from the profession list.
- Fishing: chests and trunks fished up count as chests.

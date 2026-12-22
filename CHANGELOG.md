# Igigal

## 3.5.0
- New module **Igigal_MarkPing** (`/isaret`): a wheel at the cursor for raid markers, ground markers and pings. Click the Igigal logo in the middle to switch between marking (gold logo) and pinging (blue logo).
- Mark & Ping: opens with Alt + left-click (Ctrl, Shift or key binding only are options) on a mob, player, nameplate or empty ground, also in combat. The game's four pings (Attack, Warning, On my way, Assist) on the target or an exact spot on the ground. Key bindings for the target wheel, the unit under the cursor, the ground wheel and "next free marker". Icon order, size and closing time can be changed.
- Mark & Ping: set the open/close key in the Mark/Ping tab (one key: target wheel, or ground wheel without a target). "Always on" keeps the wheel on screen, follows your target, also in combat; drag it by the logo to move it, lock or reset its place (`/isaret sabit`).
- New Igigal logo in the addon list, on the minimap button and in the window. The window is wider and the tabs fit their text.

## 3.4.0
- New module **Igigal_Sparkles** (`/parla`): sparkles on the nearest herb, ore vein, chest, footlocker, quest object, fishing pool or corpse with loot; each type can be switched on or off. Keeps the game's own quest item sparkle on after graphics changes. A marker above the object (type icon and an arrow pointing down). Five styles or marker only, a colour per type, size, brightness, a live preview, optional name and sound, grey when unusable, profession check, and self-cast protection. Changed game settings go back on logout.
- Sparkles: herbs, ore and chests are found on WoW Forever (world objects were missed); the sparkle is attached to the object's nameplate and follows it. New: double-arrow marker, glow style, direction and distance options. Option buttons no longer start empty.
- New module **Igigal_KeySpell** (`/igitus`): an on-screen keyboard with a numpad and mouse buttons that shows every key binding by icon and name. Drag spells, items, macros and mounts onto keys; click to move or swap; right-click to clear; Shift / Ctrl / Alt layers; an Unbound panel; 17 keyboard layouts with calibration; real key presses flash on screen; Bartender4 / ElvUI, stance and pet bars recognised.
- KeySpell profiles: each character on each realm keeps its own key layout; load another character's layout, named snapshots (8 per character), automatic backup before loading or importing, undo, and text export / import.
- KeySpell window: themes, search by spell or key, "Free only" view, bound/free counter, ask before replacing a bound key, 3-12 mouse buttons.
- KeySpell commands: `/iks` toggles the window; `numpad`, `kontrol`, `sıfırla`, `profil`, `kaydet`, `yükle`, `geri`, `dışa`, `içe`, `düzen`, `fare`, `ölçek`, `tema`, `boşlar`, `ara`, `ham`, `yardım`.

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

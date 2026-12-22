# Igigal

*Igigal* is Sumerian for "the wise one, the great eye". A modular World of Warcraft addon for **WoW Forever** (Interface 16001), in English, Turkish, German, French, Russian and Chinese.

Igigal answers the questions you ask yourself while playing: *How much is my fishing worth per hour? Who rolled Need on that item? Which recipe makes the most profit? Where is that mob? Which of my characters has the reagents?*

It only reads what the game shows you. It never casts, loots, rolls, crafts, buys or sells for you.

## Modules

Each module is its own addon folder and can be turned on or off in the AddOn list or in Igigal's settings. A module you switch off is not loaded at all.

| Folder | What it does |
|---|---|
| `Igigal` | Core (required): main window, settings, languages, prices, minimap button |
| `Igigal_Fishing` | Fishing session: catches, chests, value per hour, history |
| `Igigal_Rolls` | Need / Greed / Disenchant / Pass: who rolled what on each item |
| `Igigal_Crafting` | Profession profit: cost vs. auction price, multi-yield recipes, shopping plan |
| `Igigal_Finder` | Target finder: type a few letters, mark the mob (one click), direction arrow, minimap path |
| `Igigal_Inventory` | Bags, bank, mail and alts: where each reagent is, in the profession window and tooltips |
| `Igigal_MarkPing` | A wheel at the cursor for raid markers, ground markers and pings; the logo in the middle switches between marking and pinging |
| `Igigal_Sparkles` | Sparkles on nearby herbs, ore, chests, quest objects, fishing pools and corpses with loot; each type on or off |
| `Igigal_KeySpell` | An on-screen keyboard showing every binding; drag, move and swap bindings, with layers, a numpad, 3-12 mouse buttons, 17 keyboard layouts and a key profile per character |

## Features

### Fishing
Know exactly what a fishing session earns you.
- The timer starts with your first cast and pauses by itself when you stop fishing for a while, so gold per hour stays honest.
- Casts, catches, hit rate and how many got away.
- Fish and chests are counted apart. A trunk you fish up counts as a chest, and what you find inside counts as chest loot. Gold from chests is added too.
- Every item with its quantity, unit price and total, sorted by value, count or last caught. A sound plays for rare catches.
- **Fish History** keeps your past sessions with their totals, so you can compare spots and days.

### Need / Greed
See who picked what, and who won, for every item rolled in your group.
- Need, Greed, Disenchant and Pass for each player, with the roll numbers and the winner.
- One record per dungeon or raid, with older records kept in an archive.
- **Players** view: who won how many items in this record.
- A small tracker window shows the rolls live while they happen. A **Test** button shows how it looks.

### Profession profit
Find out which recipe is worth crafting before you buy the reagents.
- Recipes are read from your profession window, for every profession, and kept for all your characters. You can see which character knows a recipe.
- **Cost** from reagent prices; reagents a vendor sells (thread, vials, flux) use the vendor price when it is cheaper.
- **Sale (unit)** is the price you see in the auction house. Recipes that make several items (2 to 4 grenades) use the average count.
- **Net profit** and profit % after the 5% auction house cut.
- Prices come from Auctioneer, Auctionator, TSM or AuctionMaster. A price you see in the auction house within the last hour takes priority, so Igigal shows the same price as the AH. A green tick means "seen just now", an orange tag means "from an old scan".
- **Refresh AH prices** (with Auctionator): searches the recipe's product and reagents in the open auction house with one click.
- Filters (profitable, fully priced, known), sorting, and a **make or buy** comparison.
- **Used in** search: every recipe that uses a reagent.
- **Plan**: add the recipes you want to make; Igigal adds up the reagents, what you already have and what is missing, and writes a shopping list to your own chat.

### Target finder
Find a mob, NPC or player by typing the first few letters of its name.
- **Search** targets and marks it in one click (a circle by default). Dead ones are skipped; several matches get different marks.
- A sound and an on-screen banner when it appears. A **watch list** warns you whenever a name you care about shows up, even with no search running.
- A **direction arrow** at the top of the screen with the distance and coordinates, and a dotted path on the minimap.
- A visible mob gives the arrow its live direction from its nameplate. A mob out of sight points you to its nearest spawn point, taken from Forever QuestieDB.
- The game's own `/tar` command works too.
- Fair play: the finder stops during combat, never searches for enemy players, and is off in battlegrounds and arenas.

### Inventory
Stop logging in to every alt to find your reagents.
- Igigal records the bags, bank, mailbox and account bank of each of your characters (same realm).
- **Where are the reagents?** panel next to the profession window: for the selected recipe, how many of each reagent you have and where. It also tells you what to take from the bank, what to fetch from which alt, and what is missing with its auction price.
- Item tooltips show who has how many: "You: Bags 1 · Bank 2 / Alt: Bags 1".
- The crafting **Plan** counts reagents from all your characters.

### Mark and ping wheel
- **Alt + left-click** a mob, player or nameplate for the target wheel, or empty ground for the ground wheel. Ctrl, Shift or key bindings only are options. Works in combat.
- **Click the Igigal logo in the middle** to switch between marking (gold) and the game's Ping System (blue).
- Marks: the 8 raid markers on your target (click the same icon again to remove it), or the 8 ground markers (needs a group).
- Pings: Attack, Warning, On my way and Assist, on your target or on the exact spot you click on the ground.
- Key bindings (Game Menu > Key Bindings > AddOns): target wheel, unit under the cursor, ground wheel, next free marker.
- **Open/close key:** pick it in the Mark/Ping tab; with a target it opens the target wheel, without one the ground wheel.
- **Always on:** keep the wheel on screen, drag it by the logo to any place and lock it. It follows your target, also in combat; right-click the logo to switch target / ground.
- Every mark and ping needs your click and uses the game's secure buttons. In a raid only the leader and assistants can mark.

### Sparkles
A glow on the gatherable object nearest to you, so herbs and ore are easy to spot.
- Switch each type on or off: herbs and flowers, ore veins, chests and treasure, rogue footlockers, quest objects, corpses with loot left, skinnable corpses, fishing pools and other objects.
- **Quest items** keep the game's own loot sparkle on. A graphics preset turns it off; Igigal turns it back on.
- A **marker above the object**: an icon for its type in a coloured ring with an arrow pointing down, two arrows flowing down, a single arrow, or none.
- Six styles (glints, halo, pulse, beacon, glow, all in one) or no glow at all (marker only), a colour per type, size and brightness, and a live preview in the **Sparkles** tab.
- A grey sparkle means you can't use it right now (skill too low or too far). Herbs, ore and skinning can be limited to characters that have the profession.
- How far to look: all around, in front of you or straight ahead, and the distance.
- Optional: the object's name, a sound when a herb, ore or chest is found, hide in combat.
- **Self-cast protection:** while the game's interact target has picked a player or NPC, spells cast without a target could land on it, so Igigal pauses the interact target in combat and next to living units, and turns it back on after you walk a few yards. Vendors and bankers are left alone.
- How it works: the game's interact key system picks one nearby object (within about 15 yards); Igigal reads its type from the cursor icon and name and draws the sparkle where its nameplate is. The game settings it changes are put back when you log out or switch the module off.
- `/parla` opens the tab; `/parla aç`, `kapat`, `bitki`, `maden`, `sandık`, `görev`, `balık`, `ceset`, `stil`, `test`, `geri`, `yardım`.

### Key binding (KeySpell)
See every key binding at a glance and change it with the mouse.
- `/igitus` (or the **Keys** tab) opens a keyboard that looks like your real one, with a numpad and the mouse buttons. Every key shows the icon and name of the spell, macro or item bound to it.
- **Colours:** green = spell, macro or item; yellow = a game command (move forward, open map…); grey = an empty action bar slot; a "?" = a spell this character does not know (an account-wide binding from another character); gold frame = the key you picked up; blue = a locked Shift/Ctrl/Alt; pink = the key being calibrated.
- **Bind:** drag a spell from the spellbook (P), an item from your bags, a macro or a mount onto a key.
- **Move or swap:** click a bound key, then click an empty key to move it or a bound key to swap the two. **Right-click** clears a key or cancels the pick.
- **Layers:** hold Shift / Ctrl / Alt, or click the Shift / Ctrl / Alt keys on screen to lock them. The key labels show the layer (`S1` = Shift+1, `CA4` = Ctrl+Alt+4).
- **Unbound:** lists the spells in your spellbook that have no key; click an icon, then a key.
- **Keyboard layouts:** Türkçe Q (default), Türkçe F, English US/UK, Deutsch, Schweiz, Français, Belgique, Español, Italiano, Português, Svenska/Suomi, Dansk, Norsk, Čeština, Dvorak, Colemak. **Calibrate** teaches a key the layout gets wrong: click it on screen, then press it on your keyboard.
- Pressing a real key makes its on-screen key flash, so you see which is which.
- Recognises the buttons of Bartender4, ElvUI and other LibActionButton bars, stance bars and pet bars.
- **Profiles per character:** every character on every realm keeps its own key layout (a Paladin, a Warlock and a Shaman each get their own). The **Profiles** panel lists all your characters with class icons; **Load** copies another character's layout onto this one. Turn off "Keys for this character only" to share one layout across all characters.
- **Snapshots and undo:** save named backups of your keys (up to 8 per character); loading a profile or importing makes an automatic backup first; **Undo** reverts the last change.
- **Export / import** as plain `KEY=ACTION` text to share a layout or move it between accounts.
- **Search** by spell or key name (`shift-f`), **Free only** dims bound keys so the free ones stand out, and a bound/free counter. **Ask before replacing** confirms before a drop overwrites a bound key.
- **Mouse buttons:** set how many buttons your mouse has (3-12) and Mouse 3 to Mouse 12 appear as keys.
- **Themes:** Gold, Arcane, Fel, Frost, Blood, Glass.
- **Quick Keybind** opens the game's own quick keybind mode.
- **Commands** (`/iks`, `/igitus` or `/igikeys`): no argument opens / closes the window; `numpad` shows / hides the numpad; `kontrol` lists numpad bindings in chat; `sıfırla` resets window position, scale, theme and calibration (not your keys); `profil`, `kaydet [name]`, `yükle <name-realm>`, `geri`, `dışa`, `içe`, `düzen [layout]`, `fare <3-12>`, `ölçek <0.6-1.5>`, `tema [name]`, `boşlar`, `ara <text>`, `ham`, `yardım`.
- Saved in the game's own key bindings, exactly like the game's Key Bindings window. In combat the window darkens ("In combat - paused") and nothing can be changed.
- Rank warning: WoW binds a spell by name, so a key uses the highest rank you have; for a fixed rank, bind an action bar button instead.

### Core
- Six languages: English, Turkish, German, French, Russian and Chinese, switchable in the settings. A bundled font shows Turkish letters correctly.
- Minimap button, key bindings, movable windows.
- Every module and every option can be turned off.

## Screenshots

In-game screenshots from WoW Forever; fishing, rolls and the mark and ping wheel were rendered in the WoW UI Simulator with sample data.

**Mark and ping wheel:** click the logo in the middle to switch between marking (gold) and pinging (blue).

![Mark and ping wheel](docs/markping-wheel.png)

**Mark and ping settings:** icon order, always-on wheel, open/close key and trigger.

![Mark and ping settings](docs/markping.png)

**Sparkles in the game:** a herb with the double-arrow marker, and the "all in one" style with a light beam and ring.

![Sparkles in the game](docs/sparkles-ingame.png)

**Sparkles:** choose what sparkles, with a colour per type and a live preview.

![Sparkles](docs/sparkles.png)

**Key binding:** every key shows what it does; drag spells onto keys. Each character keeps its own layout.

![Key binding](docs/keys.png)

**Profession profit:** cost, unit sale price and net profit for every recipe.

![Profession profit](docs/crafting.png)

**Target finder:** type the first letters of a name; a mark, an arrow and a sound when it is found.

![Target finder](docs/finder.png)

**Settings:** language, and every module can be switched on or off.

![Settings](docs/settings.png)

**Fishing:** catches, hit rate, gold per hour and the value of everything you fished up.

![Fishing session](docs/fishing.png)

**Need / Greed:** who rolled what on each item, and who won.

![Roll tracker](docs/rolls.png)

## Install

Install it from CurseForge, or copy all the `Igigal*` folders into `World of Warcraft\_forever_\Interface\AddOns\`.

Optional:
- an auction addon (Auctioneer, Auctionator, TSM or AuctionMaster) for auction prices; without one, vendor prices are used,
- Forever QuestieDB for target finder positions.

## Commands

| Command | What it does |
|---|---|
| `/igi` | Open the main window (also `/igigal`) |
| `/bul <name>` | Search for a mob, NPC or player; `/bul` alone stops; `/bul test` shows diagnostics |
| `/igienv` | Recount your bags |
| `/isaret` | Mark and ping wheel for your target; `/isaret zemin` (ground), `/isaret sabit` (always on), `/isaret ayar` (settings), `/isaret yardım` |
| `/parla` | Sparkles tab; `/parla bitki`, `/parla maden`, `/parla yardım` |
| `/igitus` | Open the key binding keyboard (also `/igikeys`); `/igitus numpad`, `/igitus kontrol` |

## Safe to use

Igigal follows Blizzard's addon rules. It reads game events and shows information; it does not automate anything. Targeting and marking happen only when you click or press a key. It writes to chat only when you press a button, and only to your own chat window.

## Türkçe

Igigal, oyun oynarken sorduğun soruları cevaplar: *Balıkçılık saatte ne kazandırıyor? O eşyaya kim Need attı? Hangi tarif en kârlı? O mob nerede? Malzemeler hangi karakterimde?*

- **Balıkçılık:** süre, yakalama, isabet oranı, saatlik kazanç, balık ve sandık ayrı ayrı; geçmiş oturumlar.
- **Need / Greed:** her eşyada kim ne attı, zar sayıları, kazanan; zindan başına kayıt ve canlı zar penceresi.
- **Meslek kârı:** bütün mesleklerin tarifleri; maliyet, AH birim fiyatı, net kâr ve %; AH'de gördüğün fiyatla aynı fiyat; tek tıkla AH fiyatlarını yenileme; üret mi al mı; malzeme araması; üretim planı ve alışveriş listesi.
- **Hedef bulucu:** ilk birkaç harfle arama; tek tıkla hedef al ve işaretle (ölüyü almaz); sesli ve yazılı uyarı; izleme listesi; yön oku, uzaklık, koordinat ve mini haritada noktalı yol; görünmeyen mob için Questie'deki en yakın doğma noktası. Savaşta durur, düşman oyuncu aramaz, savaş alanı ve arenada kapalıdır.
- **Tuş atama (KeySpell):** gerçek klavyene benzeyen bir klavyede her tuşun ne yaptığı ikon ve adla görünür; sürükle-bırakla ata, tıklayarak taşı veya yer değiştir, sağ tıkla kaldır; Shift / Ctrl / Alt katmanları, numpad, 17 klavye düzeni (varsayılan Türkçe Q) ve kalibrasyon; her karakter (her sunucuda) için ayrı tuş profili, yedekler, geri al, dışa / içe aktarma, arama, 3-12 fare tuşu; `/iks yardım`.
- **Parıltı:** yakındaki bitki ve çiçek, maden, sandık, kilitli sandık, görev nesnesi, balık sürüsü ve ganimeti kalan cesetlerin üstünde parıltı; her tür ayrı açılıp kapanır; tepesinde türün simgesi ve aşağıyı gösteren ok; görev eşyalarında oyunun kendi parıltısı açık kalır; 5 stil, türe göre renk, önizleme; kendine büyü koruması; `/parla yardım`.
- **Envanter:** bütün karakterlerinin çanta, banka, posta ve hesap bankası; meslek penceresinin yanında "Malzemeler nerede?" paneli (bankadan al, alt karakterden getir, eksik); eşya ipucunda kimde kaç tane.

Sadece okur; hiçbir şeyi otomatik yapmaz. Ayrıntılı Türkçe açıklama: [Igigal/README.md](Igigal/README.md).

## Fonts

`Igigal/Fonts` contains Carlito, licensed under the SIL Open Font License (see `Igigal/Fonts/Carlito-OFL-LICENSE.txt`).

## License

Copyright (C) 2026 Sarware

Igigal is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. See [LICENSE](LICENSE).

Parts of `Igigal_MarkPing` are adapted from EasyMarks Forever and EasyMarks Forever Configurable (MIT License, copyright (c) 2026 Hammerdance and the fork authors); the notice is in `Igigal_MarkPing/THIRD-PARTY.txt`.

The bundled Carlito font keeps its own SIL Open Font License (`Igigal/Fonts/Carlito-OFL-LICENSE.txt`).

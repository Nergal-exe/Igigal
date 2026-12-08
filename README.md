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
| `Igigal_KeySpell` | A keyboard on screen: drag a spell, item, macro or mount onto a key to bind it |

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

### Key binding (KeySpell)
Bind your spells by dragging them onto a keyboard.
- The **Keys** tab shows a keyboard with every key's current binding as an icon.
- Pick up a spell from the spellbook (P), an item from your bags, a macro or a mount, and drop it on a key. Right-click a key to clear it.
- Buttons above the keyboard switch to Shift, Ctrl, Alt, Ctrl+Shift and Alt+Shift keys. Mouse buttons 3-5 and the mouse wheel are on the keyboard too.
- Bindings are saved in the game's own key bindings, exactly like the game's Key Bindings window. The game does not allow changes during combat.

### Core
- Six languages: English, Turkish, German, French, Russian and Chinese, switchable in the settings. A bundled font shows Turkish letters correctly.
- Minimap button, key bindings, movable windows.
- Every module and every option can be turned off.

## Screenshots

Rendered in the WoW UI Simulator with sample data.

**Profession profit:** cost, unit sale price and net profit for every recipe.

![Profession profit](docs/crafting.png)

**Fishing:** catches, hit rate, gold per hour and the value of everything you fished up.

![Fishing session](docs/fishing.png)

**Need / Greed:** who rolled what on each item, and who won.

![Roll tracker](docs/rolls.png)

**Key binding:** drag spells onto the keyboard.

![Key binding](docs/keys.png)

## Install

Install it from CurseForge, or copy the six `Igigal*` folders into `World of Warcraft\_forever_\Interface\AddOns\`.

Optional:
- an auction addon (Auctioneer, Auctionator, TSM or AuctionMaster) for auction prices; without one, vendor prices are used,
- Forever QuestieDB for target finder positions.

## Commands

| Command | What it does |
|---|---|
| `/igi` | Open the main window (also `/igigal`) |
| `/bul <name>` | Search for a mob, NPC or player; `/bul` alone stops; `/bul test` shows diagnostics |
| `/igienv` | Recount your bags |
| `/igitus` | Open the key binding keyboard (also `/igikeys`) |

## Safe to use

Igigal follows Blizzard's addon rules. It reads game events and shows information; it does not automate anything. Targeting and marking happen only when you click or press a key. It writes to chat only when you press a button, and only to your own chat window.

## Türkçe

Igigal, oyun oynarken sorduğun soruları cevaplar: *Balıkçılık saatte ne kazandırıyor? O eşyaya kim Need attı? Hangi tarif en kârlı? O mob nerede? Malzemeler hangi karakterimde?*

- **Balıkçılık:** süre, yakalama, isabet oranı, saatlik kazanç, balık ve sandık ayrı ayrı; geçmiş oturumlar.
- **Need / Greed:** her eşyada kim ne attı, zar sayıları, kazanan; zindan başına kayıt ve canlı zar penceresi.
- **Meslek kârı:** bütün mesleklerin tarifleri; maliyet, AH birim fiyatı, net kâr ve %; AH'de gördüğün fiyatla aynı fiyat; tek tıkla AH fiyatlarını yenileme; üret mi al mı; malzeme araması; üretim planı ve alışveriş listesi.
- **Hedef bulucu:** ilk birkaç harfle arama; tek tıkla hedef al ve işaretle (ölüyü almaz); sesli ve yazılı uyarı; izleme listesi; yön oku, uzaklık, koordinat ve mini haritada noktalı yol; görünmeyen mob için Questie'deki en yakın doğma noktası. Savaşta durur, düşman oyuncu aramaz, savaş alanı ve arenada kapalıdır.
- **Tuş atama (KeySpell):** ekrandaki klavyeye büyü, eşya, makro veya bineği sürükleyip bırakarak tuş ata; sağ tıkla boşalt; Shift / Ctrl / Alt'lı tuşlar.
- **Envanter:** bütün karakterlerinin çanta, banka, posta ve hesap bankası; meslek penceresinin yanında "Malzemeler nerede?" paneli (bankadan al, alt karakterden getir, eksik); eşya ipucunda kimde kaç tane.

Sadece okur; hiçbir şeyi otomatik yapmaz. Ayrıntılı Türkçe açıklama: [Igigal/README.md](Igigal/README.md).

## Fonts

`Igigal/Fonts` contains Carlito, licensed under the SIL Open Font License (see `Igigal/Fonts/Carlito-OFL-LICENSE.txt`).

## License

Copyright (C) 2026 Sarware

Igigal is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. See [LICENSE](LICENSE).

The bundled Carlito font keeps its own SIL Open Font License (`Igigal/Fonts/Carlito-OFL-LICENSE.txt`).

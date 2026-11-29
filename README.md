# Igigal

*Igigal* is Sumerian for "the wise one, the great eye". A modular World of Warcraft addon for **WoW Forever** (Interface 16001), in English, Turkish, German, French, Russian and Chinese.

Igigal only reads what the game shows you. It never casts, loots, rolls, crafts, buys or sells for you.

## Modules

Each module is its own addon folder and can be turned on or off in the AddOn list.

| Folder | What it does |
|---|---|
| `Igigal` | Core (required): main window, settings, languages, prices, minimap button |
| `Igigal_Fishing` | Fishing session: catches, chests, value per hour, history |
| `Igigal_Rolls` | Need / Greed / Disenchant / Pass: who rolled what on each item |
| `Igigal_Crafting` | Profession profit: cost vs. auction price, multi-yield recipes, shopping plan |
| `Igigal_Finder` | Target finder: type a few letters, mark the mob (one click), direction arrow, minimap path |
| `Igigal_Inventory` | Bags, bank, mail and alts: where each reagent is, in the profession window and tooltips |

## Install

Copy the six `Igigal*` folders into `World of Warcraft\_forever_\Interface\AddOns\`.

Optional: an auction addon (Auctioneer, Auctionator, TSM or AuctionMaster) for prices, and Forever QuestieDB for target finder positions.

## Commands

`/igi` main window · `/bul <name>` target finder (`/bul test` diagnostics) · `/igienv` recount bags

## Türkçe

Igigal, WoW Forever için modüler bir eklentidir: balıkçılık kârı, Need/Greed zar takibi, meslek kâr analizi, hedef bulucu ve envanter. Sadece okur; hiçbir şeyi otomatik yapmaz. Ayrıntılı Türkçe açıklama: [Igigal/README.md](Igigal/README.md).

## Fonts

`Igigal/Fonts` contains Carlito, licensed under the SIL Open Font License (see `Igigal/Fonts/Carlito-OFL-LICENSE.txt`).

## License

Copyright (C) 2026 Sarware

Igigal is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. See [LICENSE](LICENSE).

The bundled Carlito font keeps its own SIL Open Font License (`Igigal/Fonts/Carlito-OFL-LICENSE.txt`).

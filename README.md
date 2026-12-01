![TomoModForever](https://img.shields.io/badge/WoW-Forever-c9a252?style=for-the-badge) ![Interface](https://img.shields.io/badge/Interface-16001-8b6b3f?style=for-the-badge) ![Version](https://img.shields.io/badge/Version-1.4.4-ffd100?style=for-the-badge) ![Languages](https://img.shields.io/badge/Languages-EN%20%C2%B7%20FR%20%C2%B7%20DE%20%C2%B7%20ES%20%C2%B7%20IT%20%C2%B7%20PT-f2ebdb?style=for-the-badge)

# TomoModForever: a complete interface for WoW: Forever

**TomoModForever** (TMF) is a full interface replacement built for **World of Warcraft: Forever**. It started as a streamlined edition of TomoMod and has grown into an addon of its own. It keeps TomoMod's interface (unit frames, groups, nameplates, castbars, chat, bags, mail, damage meter, skins) and adds a large set of tools made for Forever's levelling, dungeons and world. Everything is drawn in Forever's colours: aged bronze, antique gold and golden yellow.

**Author:** TomoAniki · **Interface:** 16001 · **Version:** 1.4.4 · **Languages:** English, Français, Deutsch, Español, Italiano, Português (BR)

---

## Contents

- [Installation](#installation)
- [First steps](#first-steps)
- [Interface](#interface)
- [Adventure: tools for Forever](#adventure-tools-for-forever)
- [Dungeons and quests](#dungeons-and-quests)
- [World, travel and maps](#world-travel-and-maps)
- [Classes, professions and gold](#classes-professions-and-gold)
- [Chat, bags, mail and minimap](#chat-bags-mail-and-minimap)
- [Quality of life](#quality-of-life)
- [Flight games](#flight-games)
- [Settings, profiles and layout](#settings-profiles-and-layout)
- [Slash commands](#slash-commands)
- [Key bindings](#key-bindings)
- [Compatibility](#compatibility)
- [Saved data](#saved-data)
- [Not included](#not-included)
- [Palette](#palette)
- [Credits](#credits)
- [Licence](#licence)

---

## Installation

1. Download the release archive.
2. Copy the two folders into the Forever client's `Interface\AddOns\` folder:
   - `TomoModForever`
   - `TomoModForever_Options` (the settings window, loaded when you open it)
3. Start the game and enable both on the character select screen.

> Do not run **TomoMod** and **TomoModForever** at the same time: they share their Lua globals. TMF keeps its own settings (`TomoModForeverDB`), so the two never overwrite each other's profiles.

## First steps

- On first login, the **installer** walks you through the essentials: the frame style, the full HUD look, the chat, bags and the main options. You can run it again with `/tmf install`.
- `/tmf` opens the settings. They come in two modes:
  - **Simple** (default): the options a new player needs, in plain words.
  - **Expert**: every option, plus the advanced modules (TMF action bars, DoT finish, auction house, graphics, diagnostics, new ranks…). Switch at the top of the window; the change applies at once.
- `/tmf layout` enters **layout mode** to move and size every element. Elements snap to each other, and `/tmf help` lists every command.
- After each update, a **What's new** window lists the changes in your language.

---

## Interface

### Unit frames, in three styles
- **TMF**: the default style, clean bars with class colours, auras, cast and absorb display.
- **Forever**: a compact style dressed in the game's own Forever plate and ring art, with state decorations. The portrait is optional and only available in this style.
- **Animation**: an animated HUD built on arcs (health, power, threat, castbar) around the character, with a central animation. Its settings (out-of-combat opacity, size of the parts) sit under *Shared style*.

Player, target, target of target, pet (with **loyalty and diet** for hunters), focus, boss frames, and the shaman **totem bar**.

### Groups
- **Party (5)** and **Raid** frames: health, power, roles, dispellable debuffs, HoTs, resurrection tracking, summons.
- **Healer indicators**: your HoTs and shields at a glance on each frame.
- **Mana bar**: mana is rare on Forever, so the whole party's mana can be shown together.

### Combat
- **Nameplates**: TMF plates with castbars, threat colours, debuffs and target highlight.
- **Castbars**: player, target and focus, with spark animations and an interrupt-ready colour.
- **Resources**: combo points, mana, rage, energy, with a soft glow.
- **Threat bar**.
- **DoT finish** (expert, idea from *Does It Die*): tells you when your damage over time will kill the target on its own, so you can stop casting. It works without the combat log and with Forever's secret values.
- **Cooldown manager** and **spell bars**: your cooldowns as icons or bars, with proc glows and key binds.
- **Action bars** (expert, inspired by AishCore): TMF's own bars, off by default, with linked sets (bar 1 settings shared by bars 2 and 3), a magnet in layout mode for bars 1 to 8, and skins for Blizzard's bars when they are off. `/kb` opens quick key binding: hover a button, press a key.
- **Combat text**, **cursor ring**, **Bloodlust sound**, **screen edge alerts**.

---

## Adventure: tools for Forever

- **XP bar**: a Forever-style bar with rested XP, quest XP and an animation on level up.
- **Camp HUD**: near a campfire, a round HUD lets you sit with one click and shows what the camp gives you (`/tmf camp`).
- **Missing buffs**: what your group is missing from your class.
- **Trainer reminder**: every even level, a discreet reminder with the class trainer's icon, name and the cost of your new spells.
- **New ranks**: when you learn a new rank, the old one on your bars is updated (ask first or automatic). Expert.
- **Bag space**: an animated alert when your bags fill up, and **triage** that numbers the cheapest items to drop first (`/tmf triage`).
- **Notifications**: quest completed or turned in, rare loot, reputation, discovery, spells learned.
- **Quest items**: highlighted in TMF's bags (gold edge or icon) so you never sell what a quest needs.
- **Glow**: ore veins, herbs, chests and quest objects light up when you are near (idea seen in *Lueur*).
- **Gathering tips**: herb and ore tooltips show the skill the node needs, coloured by your chance to raise your skill.
- **Quest rewards**: a purse marks the choice that sells for the most at a vendor.
- **Adventure comforts** (some inspired by Leatrix Plus): accept resurrections, maximum camera zoom, hide screen effects (drunk, death), *Learn all* at trainers, hide red error messages.
- **Graphics** (expert): Forever-friendly CVar presets, all off by default.

## Dungeons and quests

### Dungeon codex (`/codex`)
- Every dungeon and raid of your level range, classic and Forever, with its route and a waypoint to the entrance (entrances from the game's own tables).
- **Dungeon quests**: where to get them, prerequisites, owned or not.
- **Elite quests** by zone, with waypoints.
- **Loot**, in its own scrollable window, with a *For me* filter (only the armour your class really uses).
- **Maps** of dungeons and raids, classic and Forever. The world map key opens the TMF map of the dungeon you are in.
- On entering a dungeon, a window lists its quests next to your objective tracker.
- A login reminder and an icon in the chat sidebar.

### Quests
- **Objective tracker** rebuilt from scratch: grouped by zone, in order, clear colours, unchecking a quest in the log removes it, party members' progress shown, position reset with `/tmf tracker reset`.
- **Quests in tooltips**: progress on mobs and items, yours and your party's.
- **Quest dialogue**: a book-style dialogue window for quest givers, written for TMF (stands down when Immersion or DialogueUI is present).
- **Auto quest**: accept and turn in, with modifiers to hold it.

## World, travel and maps

- **World map**: zone levels on the map (`/tmf maplevels`), reveal of unexplored areas, dungeon entrances, Forever's boats, zeppelins and airships with their access levels.
- **Flight timer**: time left on every flight path, learned as you fly (`/tmf flight`).
- **Transport timers**: departure times of boats and zeppelins, learned on each crossing (`/tmfboat`).
- **Waypoints**: an arrow to any point set by the codex or by hand.
- **Rares** (`/tmfrare`): Forever's rare creatures recognised on sight, with an alert and their known spots.
- **Battleground timers** (idea from *Capping*): node captures, flag respawns and the final score estimate, active only in battlegrounds.

## Classes, professions and gold

- **Hunter kit**: ammunition count with its icon (`1.2K`), exact count in the tooltip out of combat; pet happiness and loyalty, and a feed button (`/tmffeed`, bindable).
- **Companion status** (`/cs`): pet and summon state for pet classes.
- **Fishing**: one key equips the pole, applies a lure and casts, then reels in. A double right-click casts, and your weapons are put back on a few seconds after you stop. The fishing level of each zone is shown.
- **Alts** (`/tmfalts`, ported from TomoSync, without the retail Warband bank): how many of an item each of your characters owns, shown in tooltips.
- **Auction house** (expert only):
  - **Scanner**: a panel beside the auction house with a *Scan* button, an animated progress bar and the age of the last scan. Prices then appear in item tooltips.
  - **TMF shopping tab**: a tab at the bottom of the auction house. From a profession recipe, *Find the reagents* adds the recipe; the tab shows each reagent needed, in your bags and missing, with its price, and buys the missing ones at the lowest price after a confirmation.

## Chat, bags, mail and minimap

- **Chat**: Forever-themed chat with tabs (a `+` button creates new ones), copy, chat sidebar, colour themes (Forever, gold, black or class colour), and an *Overlord* tab created only when the Overlord Forever addon is installed.
- **Bags**: TMF bags with search, categories, sidebar and quest item marks.
- **Mail** (`/tml`, formerly TomoMail): a mail window in Forever's colours, quick send, contacts and alts list.
- **Minimap and info panel**: themed minimap with clock, coordinates, mail, tracking and a configurable info panel.
- **Damage meter** (`/tdm`): damage, healing and more, themed to match.
- **Skins**: tooltips (with inspect), game menu, group manager, aura frames, reputation bar, colour picker.

## Quality of life

Automations you can turn on one by one: sell junk and repair, accept group invites from friends and guild, accept summons, skip role checks, skip cinematics, fast loot, fill *DELETE* automatically, merchant tools, hide the talking head, AFK screen, CVar optimiser, frame anchors, movers and diagnostics (`/tmdiag`).

## Flight games

On a flight of one minute or more, TMF offers a little game. The game closes on landing (your game is kept until you log out), warns ten seconds before, and closes if a fight starts. `/tmfgame` opens the choice anytime.

| Game | What it is |
|---|---|
| **Curveball** | A 3D pong in a tunnel: move your paddle as you hit to curve the ball. |
| **Gems** | Match-3 with Azeroth's ores, bars and gems. Timed (90 s) or Zen. |
| **Solitaire** | Classic Klondike with cards drawn for TMF. Draw 1 or 3, undo, auto finish. |
| **Memory** | Pairs of class spells, your class or all, in three sizes. |

Records are kept per character. A favourite game can open directly without the choice.

---

## Settings, profiles and layout

- **Settings window** (`/tmf`): pages grouped by theme (home, frames, groups, combat, adventure, comfort, skins, profiles…), with a search field.
- **Profiles**: per character or shared, import and export as text, selective import, **context profiles** (switch layout by group size or role) and **backups** (`/tmf backup`).
- **Resolution presets** (`/tmf resolution`, `/tmpreset`): layouts made for common screen sizes.
- **Layout mode** (`/tmf layout`): move, size and snap every element; per-element reset.
- **Animations**: complete, reduced or none, for the whole addon.
- **Performance** (`/tmf perf`): what each module costs at login and in play.

## Slash commands

| Command | Does |
|---|---|
| `/tmf` | Opens the settings |
| `/tmf help` | Lists every command |
| `/tmf install` | Runs the installer again |
| `/tmf layout` | Layout mode |
| `/tmf modules` | Turns modules on and off |
| `/tmf backup`, `/tmf context`, `/tmf resolution` | Profile backups, context profiles, resolution presets |
| `/tmf tracker reset` | Brings the objective tracker back on screen |
| `/tmf flight`, `/tmf camp`, `/tmf triage`, `/tmf maplevels` | Flight timer, camp HUD, bag triage, zone levels on the map |
| `/tmf perf` | Performance report |
| `/codex` | Dungeon codex |
| `/tmfgame` | Flight games (`/tmfgame gems`, `solitaire`, `memory`, `curveball`) |
| `/tmfboat` | Boat and zeppelin timers |
| `/tmfrare` | Rares |
| `/tmfalts` | Items on your alts |
| `/tmfdot` | DoT finish (expert) |
| `/tmffeed` | Feed your pet (hunter) |
| `/tml` | Mail |
| `/tdm` | Damage meter |
| `/cs` | Companion status |
| `/kb` | Quick key binding |
| `/tmdiag` | Diagnostics |
| `/rl` | Reloads the interface |

## Key bindings

Under *Key Bindings > AddOns > TomoMod Forever*:

- **Fishing**: equip the pole, apply a lure, cast, reel in.
- **Feed pet** (hunter).

## Compatibility

- **Questie**: TMF steps back on the objective tracker and auto quest when Questie handles them.
- **Overlord Forever**: its messages get their own chat tab.
- **Immersion** and **DialogueUI**: TMF's quest dialogue stands down.
- **TomoMod**: not at the same time (see Installation).

## Saved data

| Saved variable | Holds |
|---|---|
| `TomoModForeverDB` | Profiles and settings |
| `TomoModForeverCharDB` | Per character data (records, camp, triage…) |
| `TomoModForeverFlightDB` | Learned flight and transport times |
| `TomoModForeverMailDB` | Mail contacts and history |
| `TomoModForeverAltsDB` | Your characters' items (alts) |
| `TomoModForeverAHDB` | Auction house prices and shopping list |
| `TomoModForeverDamageMeterDB` | Damage meter |
| `TomoModForeverCompanionDB` | Companion status |

## Not included

These TomoMod modules have no use on Forever and are left out: Mythic+ (studio, tracker, score, keys, teleports), housing, skyriding, world quests, compass, consumable tracker, prey tracker, class reminder, gear advisor, loot browser, profession helper, auction recipe tracker (replaced by TMF's own auction house tools), tooltip IDs and the character skin.

## Palette

| Role | Colour |
|---|---|
| Borders and ornaments | Aged bronze `#8B6B3F` |
| Frames | Antique gold `#C9A252` |
| Titles | Golden yellow `#FFD100` |
| Text | Off-white `#F2EBDB` |

---

## Credits

TMF is written by TomoAniki. Some data and ideas come from other people's work, with thanks:

**Data and art used in TMF**
- **Santiago Reyes**, *Atlas de Azeroth: Forever* (https://sreyesmaps.com/): the maps of the new Forever dungeons, used with his permission. All rights stay with him; see `Assets/Textures/DungeonMaps/Reyes/CREDITS.txt`.
- **ForeverDungeonRoutes** by Checkov23 (MIT, https://github.com/Checkov23/ForeverDungeonRoutes): classic dungeon and raid maps and routes.
- **ForeverLoot** by its author: dungeon loot data in the codex, used with permission.
- **ShortestPathForever** by cjber (GPL-3.0): taxi paths for the flight and transport timers.
- **KW Boats And Zeppelins** by Krool, and **OpenMap** and its contributors: Forever's transports, zone levels and dungeon entrances.
- **foreverchanges.pro**: elite and dungeon quest data. **Wowhead**, wowtbc.gg and Mobalytics: loot, trainer and camp data.
- **FlareUI** by Malkkav (MIT, https://github.com/malkkav/FlareUI): the official skin of the Forever frame style (geometry, art slicing, placement and state art) follows its Forever Style, rewritten for TMF.

**Ideas, written for TMF (no code taken)**
- **Does It Die** (Joe Greive): the DoT finish.
- **Capping** (BigWigsMods): the battleground timers.
- **RareScanner**: recognising rares.
- **Auctionator**: the auction house scanner and shopping tab. Auctionator is *All Rights Reserved*, so only game facts were used.
- **Blackthornes Pets**: facts about Forever's pet API.
- **DialogueUI** by Peterodox (https://github.com/Peterodox/YUI-Dialogue): the idea of the quest dialogue. TMF's dialogue and its textures are its own.
- **AishCore**: the camp HUD, XP bar, missing buffs, new spell ranks and action bar sets.
- **Leatrix Plus**, **Lueur**, **LootTriage**, **ForeverLootSparkles**, **ForeverDungeonJournal**, **EllesmereUI**: inspirations for the adventure comforts, the glow, bag triage, quest item highlights, the codex quests, and the cursor ring and movers.
- **TomoSync** (TomoSuite, by TomoAniki): the alts item counts.

## Licence

Copyright © 2026 TomoAniki. TomoModForever is released under a custom licence: all rights reserved, excluding third-party libraries and resources, which keep their own licences (see `LICENSE` and the notices in the files concerned).

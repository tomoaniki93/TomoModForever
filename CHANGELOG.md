## ####################################

## CHANGELOG 2.1.0 - Release

A rethink of how TomoMod Forever is set up and set: the settings become the **Grimoire**, the setup becomes the **Campfire**, every element of the addon gets its own switch, one HUD stays, and the download gets much lighter.

#### The Grimoire (settings)

- **New** - `TomoModForever_Options/Config/ConfigUI.lua` is rewritten. The settings are a book docked on the edge of the screen (right by default, left with the side button or in Tools > Preferences), full height, so the game stays visible while you change things. The spine (on the screen edge) holds one bookmark per chapter: Home, Hero, Group, Combat, Adventure, Interface, Comfort, Trade, Tools, with how many elements of each are lit; then edit mode, Campfire, see-through, side, close.
- **New** - A chapter lists its elements as cards: round icon in a gold socket, name, one line saying what it does, a wax-seal switch. Clicking the seal lights the element or puts it out (stamp animation, live through the module lifecycle, or a reload asked once for the few that need it). *All on* / *All off* per chapter.
- **New** - Hovering a card makes the real element glow on screen: gold brackets around it and its name above (`O.Highlight`). When it is not on screen right now (no target, no group), the card says so.
- **New** - Clicking a card opens its sheet: the book opens wider (904 instead of 486), the element's settings page below a header with its icon, its seal, *Show me* and *More settings*.
- **New** - Home: a campfire banner with your name, the progress of every chapter (lit / total, coloured bar), Campfire, Edit mode, What's new, and a tip.
- **New** - The search box finds elements (name and description) and, after indexing every page once, the settings inside them.
- **Changed** - Titles use the game's own font (Friz Quadrata), body text stays Poppins. Leather spine, dark vellum page, gold filigree corners: textures made for TMF in `Assets/Textures/Grimoire/` (generated, RLE TGA, about 600 KB together).
- **Changed** - Ghost mode is kept: the book fades while a slider is dragged and while Alt is held; the see-through button fades it whenever the mouse leaves it.
- **New** - Tools > Preferences (`Panels/Preferences.lua`): the global animation level, the Grimoire and Campfire animations, side and size of the Grimoire, the quiet login line and the list of commands (what the 2.0 Home page held besides the dashboard).
- **Removed** - `Panels/Home.lua` (the 2.0 dashboard) and `Config/Presets.lua` (the role presets): the Grimoire's Home and the Campfire replace them.

#### Every element has its switch

- **New** - `Core/ModuleHub.lua`: 85 switches plus the Tools links, each with its chapter, icon, name, description, switch, settings page and the frame to light up. Registered modules switch through the registry and its lifecycle; the others through a plain saved flag (`path`), with a reload asked when needed. New switches: each unit frame (player, target, target of target, focus, pet), boss frames, totem bar, level up, TMF action bars, damage meter.
- **New** - The damage meter can be switched off (`damageMeter.enabled`, Combat chapter). It then stands down for the session like when the standalone TomoDamageMeter is installed, `/tdm` does nothing, and Blizzard's own meter comes back (`damageMeterEnabled` CVar).
- **Changed** - No more simple and expert modes. `K.Expert()` now answers per page: each page keeps its advanced groups folded under *More settings* (sheet header or the notice at the end of the page), remembered page by page (`configGUI.advPages`). Outside a page build it answers true, so no page is hidden from the Grimoire any more (Diagnostics, Graphics, New ranks, Auction house, DoT finish, Threat bar).
- **Changed** - The TMF action bars, the threat bar, DoT finish and the auction house tools no longer depend on the expert mode: their own switch decides. They are off by default; a player who was in simple mode keeps them off (migration `v210Hub`), a player who was in expert mode keeps them as they were.

#### Auction house: selling

- **New** - `Modules/QOL/Forever/AuctionSell.lua`: a *TMF selling* tab at the bottom of the auction house, after the TMF shopping tab. Left: every stack of your bags the auction house takes (`C_AuctionHouse.IsSellItemValid`), grouped by item, most valuable first, with its suggested price and a *Sell* button that posts it at once. Right: the chosen item, the lowest price of the last scan (count up, age), the vendor price, the unit price (gold / silver, *Suggested* to reset it), quantity (*Max*), duration 12 / 24 / 48 h, total and deposit, *Post*.
- **New** - Suggested price: the lowest unit buyout of the last scan minus a percentage (`auctionScan.sellUndercut`, 5 by default), whole silver; with no scan, three times the vendor price. A warning when the price is under the vendor's or far above the lowest.
- **New** - Commodities go up with `PostCommodity` (all at once), other items with `PostItem`, one auction per click. When the game asks for a confirmation (`AUCTION_HOUSE_POST_WARNING`), a *Confirm the post* button shows. The list follows `BAG_UPDATE_DELAYED` and `AUCTION_HOUSE_AUCTION_CREATED`; the buttons wait for the throttled message system.
- **New** - Auction house page: *Selling* card (tab on/off, undercut, default duration).

#### Codex: upcoming spells

- **New** - A *Spells* tab in the codex (`/codex sorts`): *To learn now* first (every spell you have the level for and do not know, with the total and whether your money covers it), then one line per trainer level with what is left to pay. Each spell: icon, name, rank, price, and *learned* / *to learn* / *level N* / *talent, race or quest*. Hover for the spell tooltip.
- **New** - `TomoMod_TrainerReminder.Plan()`: every spell of the class list with its state, from the same checks as the trainer reminder (spellbook, higher ranks, lines opened by talents), with the trainer's real prices when it was read.
- **Changed** - The codex window is 50 px wider (770) to make room for the sixth tab.

#### The Campfire (setup)

- **New** - `TomoModForever_Options/Config/Installer.lua` is rewritten: a night camp (stars, pines, moon), a fire crackling at the bottom (the camp flames flipbook, logs, a breathing glow, rising embers).
  - **Complete**: every element lit.
  - **Discovery** (recommended): the essentials lit, and five plain questions: Forever HUD or the game's frames, TMF chat, one sorted bag, TMF quest tracker (or Questie / the game's), auto quests.
  - **Custom**: every element listed by chapter with its seal, *All* / *None* per chapter, the description on hover.
  - Then the colour of the patterns (chat, minimap, damage meter: Forever, gold, black, class colour, applied at once) and the side of the Grimoire, then *Light the fire* writes everything (`Hub.ApplySetup`) and reloads.
- **Changed** - Closing the Campfire without finishing no longer brings it back at every login (a line in the chat says `/tmf install`). A 1.x / 2.0 player is offered it once from the What's new window (*Campfire* button).

#### One HUD

- **Changed** - The unit frames have one look: Forever, with the game's own art (plate, portrait ring, level disc, state decorations). The TMF and Animation looks are gone, and so is the classic Forever strip. `TomoMod_EnforceForeverHUD()` (called by `TomoMod_NormalizeAllElements`, the funnel of login, profile load, content swap and imports) brings every profile onto it.
- **Removed** - `Modules/Interface/AnimHUD/` (the Animation look, about 100 KB of Lua), its defaults (`unitFrames.animation`), its page, its slash command (`/tmf anim`) and its textures (`Animation/Arc*`, `Blade`, `Wave`).
- **Changed** - Frames > player / target / focus / target of target / pet: the size card sets the width and scale of the Forever art. Shared style: the look selector and the classic sizes are gone.

#### Lighter download

- **Changed** - Every TGA is RLE-compressed (lossless, checked pixel by pixel against the originals) and the oversized ones resized to what they are shown at: info panel addons icon 1024 to 64, AFK logo 1024 to 512, big logo 512 to 256, chi / holy power / arcane / soul shard flare sheets and the toast rings halved, action button skin 256 to 128.
- **Changed** - The waypoint beam atlas (`Waypoint.blp`, 4 MB uncompressed) is now `WaypointAtlas.tga` (RLE, 0.6 MB).
- **Changed** - Three lust sounds re-encoded (Vorbis q3).
- Assets: from 52 MB to 24 MB on disk (14 MB of it are the dungeon maps); the release zip goes from 19.0 MB to 15.2 MB.

#### Fixes after the first in-game test

- **Fixed** - Campfire: the fire (logs, flames, glow, embers) did not show; the clipping frame around it is gone. The progress marks under the title are solid diamonds (the glow dots were invisible). Intro reworded so `/tmf` is not split across two lines.
- **Fixed** - Grimoire: the title, the breadcrumb and the search box sit clear of the filigree corners; the divider under a sheet's header no longer overlaps the page's tab bar.
- **Fixed** - Buttons whose label is wider than their width (long French reset labels in Profiles) grow instead of spilling over their edges (`W.CreateButton`).
- **Fixed** - Codex: opening a dungeon's map while the codex is open placed the map over the codex and the two windows interleaved (codex list drawn over the map). The map now opens beside the codex (right, else left, else the codex slides to the left edge), both windows are toplevel and a click raises one whole (`DungeonMap.PlaceBeside`).

- **Fixed** - Grimoire > Hero > Castbars: the page stopped after the *Effects* card with *Page build error: Frames.lua:606: bad argument #1 to 'ipairs' (table expected, got nil)*. The `CAST_UNITS` table (player, target, focus, pet, boss) had been dropped from `Panels/Frames.lua` with the GUI rewrite while the loop that builds one card per castbar still used it. It is back, so the cards of each castbar (enable, width / height, spell icon, timer, latency or stick under the unit frame) show again, focus / pet / boss under *More settings*.
- **Fixed** - Bestiary: no kill made inside a dungeon or raid was counted. On Forever an instance hides most of what the bestiary read (the mob's name, its GUID, often its state: secret values), so the units saw nothing there. Inside instances the hostile death lines of the chat (`CHAT_MSG_COMBAT_HOSTILE_DEATH`, "X dies." / "You have slain X!", patterns built from the client's own strings) now count the kill by name: an instance is your group's alone. Level, type and rank come from the last readable look at that name. Once such a line has been read, the units stop counting in instances, so a kill never counts twice. Not checked in game yet.
- **Fixed** - Bestiary: dungeon bosses were never flagged as bosses (codex *Bosses N* total). A boss was only known by a `??` level, but Forever's dungeon bosses show a plain level (Targorr the Dread: 24 elite), and their names follow the client's language. `B.IsBoss(name, m)` now also knows a boss by its `boss1..boss8` unit token, by the encounter names of `ENCOUNTER_START` / `ENCOUNTER_END` (learned account wide in `TomoModForeverAltsDB.bestiaryBosses`), and by the boss names of the dungeon maps (`DungeonMapData.lua`, *b* and *o* pins, in English, French, German, Spanish and Portuguese) and of the codex loot (English, trash and rares left out). The names also flag the kills made before. A dungeon boss shows its level instead of `??`.
- **Removed** - Hunting feats: the *Dungeons* section (*Boss slayer*, *Dungeon sweeper*, *Delver*, 9 feats, 140 points: the total goes from 1010 to 870). What an instance lets an addon see is too thin to count them reliably. Feats already earned there stay in the saved data but no longer show nor count in the points.
- **New** - `/codex bestiaire sonde` (`/codex bestiary probe`): what the client lets the addon read on your target (readable, secret or nil: name, GUID, level, classification, type, dead, threat, tap, boss1), the number of known boss names, and whether death lines were read in an instance. `/codex bestiaire debug` also tags the kills counted as bosses and reports the death lines it cannot read.
- **Fixed** - Cinematics: every cinematic was skipped the very first time it played, a new character's intro included. On `CINEMATIC_START` a ticker ran the seen / not seen test ten times, 0.1 s apart: the first try marked the cinematic as seen and let it play, the second found it seen and cancelled it. The decision is now taken once when the cinematic starts; only a cinematic already seen is skipped (a few tries until its frame shows, then the ticker stops). A level 1 character's intro is identified by its race (`INTRO_<race>`): at the first login the zone text is often still empty, and every race's intro shared the ID `_`. Each race's intro plays once more after the update.
- **Fixed** - Campfire: on a new player's first login it could be lost for good. It opened 1.5 s after `PLAYER_LOGIN`, before the loading screen was over and before the intro began; the intro then hid the interface with the Campfire open behind it, and the Escape that skips the intro closed it (the window holds the keyboard), which counts as done. It now starts at the end of the first loading screen, waits 8 s on a level 1 character (the intro starts in that time) and while the interface is hidden. A cinematic that starts while it is open puts it away without marking it done (`TomoMod_Installer.Hide(true)`, new `IsShown()`), and it comes back when the cinematic stops (`CINEMATIC_STOP`).
- **Fixed** - Grimoire: a page that rebuilds itself after a click looked frozen. Seen on the healer indicators: picking Priest, Paladin or Shaman, Party or Raid, or ticking a spell changed nothing, the page stayed on the druid's spells. WoW fires `OnTextChanged` on an edit box's first show (and on any `SetText`) even when the text does not change; the empty-text branch of the search box then turned the view into a chapter while a sheet was still on screen, and from then on `K.RefreshPage()` only redrew the hidden list. The search box now acts only on a real change of text and leaves an open sheet alone when it is cleared, and `C.RebuildCurrentPage()` trusts the sheet on screen (and puts the view back in step) rather than the view flag.

#### Reload buttons that keep working

- **Fixed** - After a long play session the *Reload interface* entry of the chat sidebar could end in "action blocked by an addon". Forever protects `ReloadUI()` from addon Lua; the sidebar worked around it by typing `/reload` in the chat box for the player, but once the chat path had been touched by addon code during the session, that send was blocked too.
- **New** - `Core/SecureReload.lua`: every TMF reload button carries an invisible secure button running the macro `/reload` (the path the game trusts: a real click, secure code). It is parented to UIParent, so no TMF window becomes protected; hidden when combat starts, re-placed when it ends.
  - Covered: the chat sidebar, the Grimoire footer, the Campfire's *Light the fire* (the setup is written just before, in `PreClick`), the reload banner, the edit mode RL button.
  - Every TMF dialog that reloads (module reload, spec change, profile, CVars, lifecycle prompt) gets the same on its first button (`SR.HookPopup`).
  - Code paths without a click (`/tmf reset`, `/tmf uf reset`, profile import, backup restore, reset all) call `SR.Reload()`: at once outside Forever, a small dialog with a secure button on Forever, a message in combat.
  - The chat sidebar no longer writes into the chat box at all.
- **Fixed** - The reload dialog stopped on *SecureReload.lua:46: Action[SetPoint] failed because[Cannot anchor protected frames to regions]* each time it showed (module switch asking for a reload): the secure overlay was anchored to the dialog's button with `SetAllPoints`, which the client now refuses for a protected frame. The overlay is placed in absolute coordinates on UIParent from the button's rect (scale converted), and follows it while shown (`OnUpdate`, out of combat only) since a dialog can still move after `OnShow` (layout, stacked dialogs). A rect that cannot be read yet, or is secret, is tried again on the next frame.

#### Clean lint (CI)

- **Changed** - `luacheck .` goes from 204 warnings to **0 warning / 0 error**, and the CI step is now a hard gate (`continue-on-error` removed).
  - 21 module globals and slash commands of the Forever modules (Mail, Rares, Trainer, Transports, Triage, Solitaire, Spell ranks...) declared in `.luacheckrc`, plus `AuctionHouseFrame`.
  - Dead code removed: unused upvalue caches, constants and colours, unused helpers (BagBridge native slot skinning, Minimap tracking menus, the Movers hover cog, Profiles `DeepMerge`, DamageMeter `MakeBorder`, ForeverStyle `HasPower`, Curveball `ShowRect`), values computed and never read (spell breakdown totals, AFK message buffers, mail "is open" flag, CDF aura candidates).
  - Calls with an effect keep running, only their unused result is dropped (health border edges, merchant item frames, bag DB setup, cooldown manager ticker).
  - The empty branches of the Animation look (`_animHidden`, gone with AnimHUD) and of the quest tracker scroll test are folded into the conditions next to them.
  - `"211/_"` ignored: `_` stays the placeholder for skipped return values.

#### Window look: Codex or Forever leather

- **New** - Tools > Preferences > *Window look* (`chrome.style`, after a reload): the chat, the minimap, the damage meter and the dungeon map are drawn in one of two looks by `Core/ForeverChrome.lua`.
  - **Codex** (default): the look of the codex and its loot window. Plain dark panel, a 1 px line, gold square corners and a soft shadow (nine slices of `Codex/shadow`); title plates become the codex title bar (light from above, a line under it); button sockets become dark squares with a thin line; dividers become a 1 px gold rule.
  - **Forever leather**: the 1.3.9 look, unchanged (leather, bronze moulding, filigree, crest, glint).
- **New** - Codex look on the minimap: one window. The zone bar is its title bar (on top of the map, full width), the clock bar its footer (under it, its line against the map), and the frame goes round all three (`TomoMod_Minimap.FitChrome(top, bottom)`, called by `InfoPanel.ApplyStyle`; back round the map alone when the info panel is hidden). The shadow is anchored on the frame, so it follows it.
- **Changed** - The colour of the patterns of each element (Forever, gold, black, class) works in both looks: in the Codex look it colours the line and the corners.
- **Changed** - New helpers `FC.Look()`, `FC.IsCodex()`, `FC.Shade(v)` and `FC.DividerHeight(h)`, and the codex palette `FC.K`. The chat (`ChatLayout`, `ChatTabs`), the damage meter and the dungeon map ask them instead of hard-coded leather tints, so `FC.Fill` and `FC.Backdrop` paint the right surface in each look.
- **Note** - The default is the Codex look: a profile from an earlier version switches to it after the update. *Forever leather* in Preferences brings the leather back.

#### Dungeon map inside an instance

- **New** - Inside a dungeon or raid that has a map, the dungeon map window shows that instance only: the list of the other instances and its heading are hidden and the map takes their room. Outside, the full list is back (to plan the next run).
- **New** - Inside, the floor follows the player (`Here()`) until a floor is picked by hand (floor button or passage pin). Entering or leaving an instance with the window open switches between the two layouts by itself (`PLAYER_ENTERING_WORLD`, `ZONE_CHANGED*`).
- **Note** - No player arrow: on Forever the game gives an addon nothing inside an instance (no map, no position, no facing) and its own `UnitPositionFrame` draws nothing either. `/codex carte debug` (`/codex map debug`) prints what the client answers (instance, best map, `UnitPosition`, `GetPlayerMapPosition`, facing, `UnitPositionFrame` methods), for the day the position can be worked out another way.

#### Chat sidebar on hover

- **New** - Chat settings (the Chat element's sheet, `Panels/Skins.lua`): *Only when hovering the chat* (`chat.sidebar.fadeOut`, off by default). The sidebar fades out 1.5 s after the mouse leaves the chat, and comes back as soon as the mouse is over any part of it (messages, tabs, input line, the sidebar, a few pixels around), while you type, or while one of its menus (status, settings) is open. With animations off it shows and hides at once. Faded, its buttons still sit in their place.

#### Bags: throw-away marks no longer look like quest items

- **Changed** - When the bags are nearly full, the cheapest items worth throwing away (`TomoMod_Triage`, ranked) had the same gold edge and gold rank number as the quest border, so a quest item and a throw-away candidate looked alike. The throw-away edge and rank are now coral (`TRIAGE_COLOR`, `Modules/QOL/Bags/BagSlots.lua`); the gold stays for quest items and quest starters.
- **Changed** - The *To throw away #N* line of the item tooltip uses the same coral (`Modules/QOL/Forever/Triage.lua`).

#### Loot rolls: no more invisible block after a boss loot

- **Fixed** - After a boss loot in an instance, clicks on the world (camera, click-to-move) were lost in the middle of the screen until a reload. `/fstack` showed `GroupLootContainer`: TMF hid the game's roll frames, but only hid them, so they stayed in the container's list. The container kept its size and stayed shown, an invisible block that caught the mouse. A game roll frame TMF takes over is now taken out of the container (`GroupLootContainer_RemoveFrame`, new `Drop(f)` in `Modules/QOL/Forever/LootRoll.lua`) as well as hidden, and once none of the game's roll frames is left shown, the container is hidden too (`TidyContainer()`, after the `OnShow` hook and after each `HideBlizzardFrames`). The game shows it again for its next roll.

#### Diagnostics: what blocks the mouse

- **New** - `/tmf souris` (`/tmf mouse`): prints the frames under the cursor (`WorldFrame (OK)` when the clicks reach the world) and every visible, mouse-enabled frame covering 30% of the screen or more, with its name (or its named parent), strata, level, size and alpha. `/tmf souris fix` turns the mouse off on those frames (protected ones are left alone in combat), to get the camera and click-to-move back without a reload. Made to track down a report of clicks on the world being lost after a boss loot in an instance.
- **Fixed** - The first version of the command stopped on *attempt to perform boolean test on a secret boolean value*: some frames (nameplates, unit frames) answer with secret values on this client. Every question asked to a frame now goes through `pcall` and `issecretvalue`; a frame whose answer is secret is skipped.
- **Changed** - `/tmf souris fix` also turns the mouse off on the frames under the cursor, whatever their size (`WorldFrame` and forbidden frames left out), not only on the ones covering 30% of the screen: an invisible block smaller than that (the game's `GroupLootContainer` after a boss loot) escaped the fix. Without `fix`, the command always ends with the hint: put the cursor on the blocked spot, then `/tmf souris fix`.

#### Cooldown manager: hiding Blizzard's windows

- **Changed** - The four boxes that hide Blizzard's cooldown windows (Essential, Utility, Buff icons, Buff bars, `TomoMod_CDMHolders.SetViewerHidden`) move from the Minimap sheet (`Panels/General.lua`) to the Cooldown manager sheet (`Panels/CooldownManager.lua`), in their own card right under the module's switch, always shown. On the Minimap sheet they sat behind *More settings*: out of sight but still applied, so a box ticked once made the whole manager invisible and the module looked like it did nothing.
- **New** - `/tomocdm state` (`/tomocdm etat`): the whole chain, window by window. The TMF module (on, initialised), Blizzard's manager (`cooldownViewerEnabled` CVar, `Blizzard_CooldownViewer` loaded), the windows TMF hides; then for each of the four windows: shown, visible, alpha, size, parent, anchor, icons held and shown, the TMF holder it is bound to (shown, size, anchor) and its first shown icon (parent, anchor, effective alpha, size). Values the client keeps secret print as `<secret>`, never tested.

#### Spell bars: what the client answers

- **New** - `/tmf cdtest` (`Modules/QOL/CooldownForge/CDF_IO.lua`, debug family of `/tmf help`): asks the game the same questions as CooldownForge and prints the answers, never testing a secret value (printed as `<secret>`). Made to decide what the spell bars can do on Forever before changing them.
  - `/tmf cdtest`: the client (build, interface, `WOW_PROJECT_ID`, combat, addon restriction), the APIs the bars use (cooldown and charge durations, duration objects, `SetCooldownFromDurationObject`, `SetTimerDuration`, aura and totem durations, `C_CooldownViewer`), the specialization, Blizzard's windows and their spell lists, and your bars with their entries (up to 15).
  - `/tmf cdtest <id|name>`: one spell. Name, rank, known (`IsSpellKnown`, `IsPlayerSpell`, CooldownForge), the rank your spellbook gives for that name, cooldown, duration object and whether the game accepts to draw it, charges, ready for CooldownForge.
  - `/tmf cdtest aura <id|name>`: one buff on you, through every path CooldownForge has: direct read, your buff list (not read in combat), Blizzard's tracked buffs, TMF's register of readable IDs, the game's aura probe (`AuraContainer`), its instance number (`GetAuraDuration`, `GetAuraDataByAuraInstanceID`), and Blizzard's own icon.
  - `/tmf cdtest combat [...]`: the same, run by itself 1 s into the next fight, then 0.5 s after each cast of the tested spell (3 more times at most), until the fight ends; no typing needed in combat.
  - The last report is kept in `TomoModForeverDB.cdTestLast` (SavedVariables), to be read or sent after the session. The report is in French.

#### Spell bars: buffs on Forever

What `/tmf cdtest` measured on build 71427: in combat the game hides the player's buffs from addons, and the game's aura probe never drives a TMF cooldown, not even out of combat. The spell bars now keep to cooldowns and leave the buffs to Blizzard's cooldown manager, which sees them and which TMF skins.

- **Changed** - The aura probe is off (`CDF.PROBE_ENABLED = false`, `CDF_Watch.lua`): `CDF.EnsureAuraProbe` returns nil, so no hidden container is built per buff icon any more. Buffs are still followed out of combat through the readable sources.
- **Removed** - Spell bars sheet: the *Tracked buffs* button of *Create from Blizzard's cooldown lists* (a bar of buff entries is blind in combat). *Essential* and *Utility* stay.
- **Changed** - The buff tip of the spell bars sheet explains where to follow a buff in combat (the tracked buffs of Blizzard's cooldown manager) and gets an *Open the cooldown manager* button (`TomoMod_Config.OpenCategory("cdm")`). The *Buff mode per spell* card says the mode works out of combat only.
- **Fixed** - Grimoire: a long info text could end in "..." on one line instead of wrapping, the width of the page not always being resolved when it is built (`W.CreateInfoText`). The text now always wraps (`SetWordWrap`, no line limit) and gets the height of the lines counted for it.

#### Version

- **Changed** - Version 2.1.0 in both TOC files; What's new entry for 2.1.0 (`wn_210_*`, nineteen lines: `wn_210_reload` for the secure reload, `wn_210_bestiary` for the bestiary in instances and the dungeon feats removed, `wn_210_firstlogin` for the cinematics and the Campfire at a new character's first login, `wn_210_fixes` for the other fixes above, `wn_210_look` for the window look, `wn_210_map` for the dungeon map inside an instance, `wn_210_chatfade` for the chat sidebar on hover, `wn_210_bags` for the coral throw-away marks, `wn_210_cdm` for the cooldown manager's hiding boxes, `wn_210_cdmtest` for `/tomocdm state` and `/tmf cdtest`, `wn_210_cdfbuffs` for the spell bars leaving buffs to the cooldown manager) in six languages (`Locales\Locale_210.lua`).

## ####################################

## CHANGELOG 2.0.2

Fixes from players' diagnostics reports, plus two small changes made after 2.0.1 was packaged.

#### World map: action blocked in combat

- **Fixed** - `ADDON_ACTION_BLOCKED` on `Button:SetPassThroughButtons()` (the world map's quest pins) still showed up in combat after the 2.0.1 fix, 14 to 24 times per map refresh (one per quest pin). Two more sources:
  - `Modules/QOL/Forever/MapReveal.lua` no longer hooks the map's `AcquirePin` (`hooksecurefunc(WorldMapFrame, "AcquirePin")`). The hook put TMF code inside every pin the game acquired, quest pins included: it was the `[C]: in function 'AcquirePin'` line of every report. The exploration pin is now found from outside, after the map's `OnShow` and `OnMapChanged` (`ScanPins`), and drawn once when found; its `RefreshOverlays` hook does the rest as before.
  - `Modules/QOL/Forever/Toasts.lua`: clicking the "quest complete" toast called `ToggleQuestLog()` from TMF code, combat or not. It now does nothing in combat.
  - Follow-up: drawing the exploration pin as soon as it is found ran at login too, before the map had ever been shown, and the map's scroll container errored (`MapCanvas_ScrollContainerMixin.lua:520: bad argument #1 to 'ipairs'`, caught and reported once). The pin is now drawn at once only on a shown map (otherwise its `RefreshOverlays` hook draws it on the first show), and the tile size lookup no longer fails when the map has no layer data yet.
- **Note** - The `Diagnostics.lua` line at the top of those stacks is the diagnostics module recording the block, not its cause.

#### Cooldown Manager: invisible icons caught clicks

- **Fixed** - In combat, mostly in dungeons, the middle of the screen could not be clicked while nothing showed there. A Cooldown Manager bar hidden in TMF's options (`cooldownManager.hiddenViewers`) had its Blizzard viewer set to alpha 0 and its mouse input turned off, but its icons (children with tooltips) kept theirs. In combat the game laid them out under the character, invisible and catching clicks. `Modules/QOL/CooldownManager/CDMHolders.lua` now turns off the icons' mouse input too (`SetIconsMouse`), again after each of the viewer's layouts (`RefreshLayout`, `Layout`, `RefreshData`, `OnShow`), since new icons appear in combat. Their own state (click, motion) is saved and given back when the bar is shown again. Mouse input is not protected: this works in combat.

#### Totem bar

- **Fixed** - `TotemBar.lua:102: attempt to perform boolean test on local 'have' (a secret boolean value, while execution tainted by 'TomoModForever')`. When `GetTotemInfo` returns secret values, nothing is tested any more (`UpdateSecret`): the icon and the cooldown take the values as they are (no totem: no texture, empty sweep) and the button's alpha comes from `SetAlphaFromBoolean`.
- **Changed** - The bar stays shaman only: besides `TB.Initialize`, its updates (`UpdateAll`) now check the class too.

#### Hunting feats

- **Changed** - `Modules/QOL/Forever/HuntFeats.lua`: the feats list has a real scroll bar. Drag the thumb, or click the track to jump there and keep dragging; the thumb widens on hover. Before, it was only a position mark.

#### Diagnostics

- **Changed** - More game messages that are not errors are left out of the reports: `SPELL_FAILED_ONLY_STEALTHED` and "you must be in stealth mode" in six languages (druid Prowl, rogue Stealth). The French campfire message "aussi près d'une créature" is now matched with the typographic apostrophe the client sends too.

#### Version

- **Changed** - Version 2.0.2 in both TOC files; What's new entry for 2.0.2 (`wn_202_*`) in six languages (`Locales\Locale_202.lua`).

## ####################################

## CHANGELOG 2.0.1

Four additions whose ideas come from OneForAll (Smoergi). None of its code or data files are used: everything below is written for TMF, on TMF's own data (DungeonQuestPlaces.lua, DungeonQuestData.lua) and on Wowhead Forever / foreverchanges.pro for the facts.

#### Loot rolls

- **New** - `Modules/QOL/Forever/LootRoll.lua` (`TomoMod_LootRoll`): Need / Greed / Disenchant / Pass bars in the Forever look, stacked under `TomoMod_LootRollAnchor` (edit mode element "Loot rolls", sample bars while it is open). Item in its quality colour, Bind on Pickup in red, item level, time left (red under 5 s), choices the game refuses greyed out with `LOOT_ROLL_INELIGIBLE_REASONn` in the tooltip.
- **New** - Green upgrade arrow from the quest rewards' check: `DialogueRewards.lua` now exports `R.IsUpgrade` and `R.ItemLevel`.
- **New** - After a choice the bar stays dimmed with it until `CANCEL_LOOT_ROLL` (or 2 s for an item that needs no confirmation), so a declined Bind on Pickup confirmation can be chosen again.
- **New** - The game's frames: `UIParent` loses `START_LOOT_ROLL` while the module runs (given back when it is turned off); more than eight rolls at once go to the game's window. Stands down with XLoot or ElvUI.
- **Fixed** - The game's roll windows are hidden wherever they come from: the named `GroupLootFrame1..n` and the frames held by `GroupLootContainer` (`rollFrames`, its children), hooked on `OnShow`, on `GroupLootFrame_OpenNewFrame`, on `GroupLootContainer_AddFrame` and once more the frame after `START_LOOT_ROLL`. Only a roll beyond the eight bars keeps the game's window.
- **New** - Settings `lootRoll` (enabled, upgrade, grow, scale, position), page Comfort > Loot rolls, `/tmf rolltest`.

#### Restock at merchants

- **New** - `Modules/QOL/Forever/Restock.lua` (`TomoMod_Restock`): per character list (`TomoModForeverCharDB.restock.items`), panel beside `MerchantFrame` (drop an item from the bags or the merchant, typed count, cross), suggestions of the class reagents and of the hunter's ammo when the merchant sells them.
- **New** - Buying one purchase at a time (`BuyMerchantItem`), the bags counted again after each one; bundles (arrows by 200) bought one bundle per purchase. Stops on money, stock, bag space (`UI_ERROR_MESSAGE`) or the spending limit; never buys items with an extended cost. Automatic when the merchant opens (after the grey items are sold), or with the panel's button.
- **New** - Settings `restock` (enabled, auto, panel, suggest, ammoTarget, maxSpend, chat), page Comfort > Restock, `/tmf restock` (`clear` / `vider`).
- **Fixed** - Lua error `Restock.lua:114: bad argument #1 to 'tonumber' (value expected)` at a reagent merchant, while the panel listed suggestions whose item data was not cached yet (seeds, berries never carried). The `Plain(v)` helper returned no value at all instead of `nil` when the value was missing, so `tonumber(Plain(x))` was called without an argument. `Plain` now returns `nil` explicitly, in the five modules that carry it (`Restock.lua`, `LootRoll.lua`, `HunterKit.lua`, `Bestiary.lua`, `DotKill.lua`); a missing stack size falls back to 20.

#### Dungeon quests in a group

- **New** - `PartyQuests.lua` protocol: `1E` / `1D|id|...`, the quests of the current instance already done by the sender (sent with the full list), and quests turned in sent as done in the deltas. `PQ.MemberState(unit, questID)` (ready, log, done, missing, unknown), `PQ.Reported`, `PQ.CanShare`, `PQ.Share`, `PQ.ShareMany` (one every 3 s), `PQ.OnChange`, `PQ.InstanceQuestIds`, `PQ.Units`.
- **New** - Instance briefing (`DungeonCodex.lua`): in a party, a third line per quest (have it, ready, lack it, already done, unknown, in class colours), a Share button on the quests of your log a member lacks, Share all, "group: n/m with TMF" in the summary. Wider window in a group. Option `dungeonCodex.groupBriefing`.

#### Codex: Keys tab

- **New** - `Modules/QOL/Forever/Attunements.lua` (`TomoMod_Attunements`): Onyxia (Drakefire Amulet, both chains), Upper Blackrock Spire (Seal of Ascension), Scholomance (Skeleton Key, both chains), City of Dalaran (Sewer Key, both chains), Molten Core, Shadowforge Key, Prison Cell Key, Scarlet Key, Crescent Key, Workshop Key, Key to the City. Steps are quests (IDs of `DungeonQuestPlaces.lua`), items or text; states done / log / next / later; owning the key settles everything. `/tmf cles list` prints the progress.
- **New** - Codex fifth tab "Keys": progress on the list's plate, the steps numbered like the route with giver or turn-in, a waypoint per step, Next step, See the dungeon. `/codex cles`, `DC.OpenKeys(key)`. The window is 40 px wider (`W` 720, `LIST_W` 290) for the tab.

#### Quick bar

- **New** - `Modules/QOL/Forever/QuickBar.lua` (`TomoMod_QuickBar`, frame `TomoMod_QuickBarFrame`): a small bar in the spirit of the micro menu with four buttons and icons drawn for TMF (`Assets/Textures/QuickBar`: settings, codex, feats, games; white glyphs tinted gold, yellow on hover). Settings (right click: edit mode), Dungeon codex (right click: Bestiary tab), Hunting feats (tooltip: rank, kills, points), Games (`/tmfgame`, waits for the end of a fight). A button whose module is off is left out; each one can be hidden.
- **New** - Edit mode element "TMF quick bar" (group Interface, scale), row or column, button size and spacing, mouseover option with a fade (`fadeAlpha`), fully shown while the edit mode is open. Settings `quickBar`, page Comfort > Quick bar, `/tmf quickbar` (`barre`, `qb`) shows or hides it.

#### Hunting ranks and feats

- **New** - `Modules/QOL/Forever/HuntFeats.lua` (`TomoMod_HuntFeats`), on top of the bestiary. Ideas from Overlord's ranks (Troma) and retail's achievements; no code, text or art of Overlord is used.
- **New** - Hunting rank: twelve lifelong ranks per character from the bestiary's total (250 Novice hunter, 1,000 Apprentice hunter, 2,000 Young hunter, 3,500 Proven hunter, 5,000 Seasoned hunter, 7,500 Pathfinder, 10,000 Huntsman, 15,000 Master huntsman, 20,000 Grand huntsman, 30,000 Scourge of the wilds, 50,000 Legend of the hunt, 100,000 Eternal hunter), shown with an emblem (codex diamond in the tier colour, roman numeral).
- **New** - 68 feats with points (1,010 in all): General (species, zones, species at the Hunter / Master hunter ranks), By type (eight creature types, five tiers each; localized type names mapped through `C_CreatureInfo.GetCreatureTypeInfo` and a six-language fallback), Elites and rares, Dungeons (bosses, kills and instances). Computed from the bestiary record; only `feats` (dates), `featsInit` and `huntRank` are added to it. The first look stamps what the bestiary already earns, in one chat line, without notifications. Forgetting a character's bestiary forgets its feats.
- **New** - Window `TomoMod_HuntFeatsFrame`: rank header with progress to the next one, sections (Hunting ranks, General, By type, Elites and rares, Dungeons, Latest earned), rows with icon, progress bar, points and date. `/codex hautsfaits` (`feats`, `hf`), `/tmf hf`, button "Feats" in the Bestiary tab, rank in the Bestiary header. `test` shows sample notifications.
- **New** - Notifications (`Toasts.lua`) for a new rank or feat (three at most at once, the rest in one chat line).
- **New** - Rank shared on the addon channel `TMFH` (guild, group; `R|rank|ask`, one answer per channel every 10 s) and shown in player tooltips (`TooltipDataProcessor`, secret-safe). Options `dungeonCodex.huntFeats`, `huntFeatsToasts`, `huntRankTooltip`, `huntRankShare`.

#### Waypoint

- **Fixed** - `Modules/QOL/Waypoint/Waypoint.lua`: TMF no longer calls `C_Navigation.GetDistance()`, which becomes restricted in WoW Forever (a restricted function called from an addon is refused with `ADDON_ACTION_FORBIDDEN`, even inside `pcall`). The distance is now worked out from the map (`NavDistance`): player and destination turned into world yards with `C_Map.GetWorldPosFromMapPos`. Destination, in this order: the portal / entrance on the current map when the path crosses zones (`redirectInfo`), the user waypoint, the super-tracked quest on the current map (`C_QuestLog.GetNextWaypointForMap`, then `GetQuestsOnMap`). Secret values are ignored (`issecretvalue`).
- **Changed** - No distance is shown when it cannot be worked out from the map (inside an instance, destination on another continent, a quest without a point on the current map); the beacon and the arrow keep working.
- **Fixed** - `ADDON_ACTION_BLOCKED` on `Button:SetPassThroughButtons()` (world map quest pins) in combat. Opening a quest from the TMF tracker (`QuestMapFrame_OpenToQuestDetails`, closing it with `HideUIPanel(WorldMapFrame)`), its arrow (`C_SuperTrack.SetSuperTrackedQuestID`) and placing or clearing a TMF waypoint (`WP.NewWaypoint`, `WP.ClearWaypoint`, used by the codex, the Keys tab and the map markers) made the game refresh the map's quest pins inside TMF's call. In combat these actions now wait for its end (`TMF.AfterCombat`, one chat line `tmf_after_combat` in six languages); the codex's zone map does not open in combat.

#### Version

- **Changed** - Version 2.0.1 in both TOC files; What's new entry for 2.0.1 (`wn_201_*`, including the fixes `wn_201_rollfix`, `wn_201_combat` and `wn_201_restockfix`) and the new strings in six languages (`Locales\Locale_201.lua`).

## ####################################

## CHANGELOG 2.0.0 - Release

2.0 rebuilds what you touch to set TMF up: the core, the settings window, the edit mode, the setup wizard and the welcome window. The modules themselves (frames, groups, plates, chat, bags, codex, bestiary, games...) are unchanged and plug into the new core. 1.x settings, profiles and positions carry over automatically.

#### Core

- **New** - `Core/TMF.lua`, the `TomoModForever` namespace shared by the 2.0 files: `T(fr, en)`, `Print` / `Warn`, `SafeCall` (errors reported once, with the module name), events (`On` / `Off`), internal messages (`Listen` / `Fire`), combat gate (`InCombat`, `AfterCombat(key, fn)` runs once when combat ends), settings paths (`Get` / `Set` / `Default` / `Copy`), `OpenOptions(page)`, `ToggleOptions`, `OpenInstaller`.
- **New** - `Core/Theme.lua` (`TomoMod_Theme`), the design system: one palette (bronze, antique gold, warm greys, state colours), Poppins in three weights, pixel-perfect borders that follow the UI scale, panels, soft shadow, dividers, tooltips, fades, badges, buttons in four kinds (primary, secondary, ghost, danger) and icon buttons. 46 line icons drawn by `Tools/gen_ui_icons.py` (`Assets/Textures/UI/`), so arrows, ticks and crosses no longer depend on font glyphs.
- **New** - `Core/Slash.lua`: one table drives `/tmf` and generates `/tmf help` (essentials) and `/tmf help all` (every command, by family). Every 1.x command and alias still works. `/tmf testbuff` is gone (it reset the player frame's position).
- **Changed** - `Core/Init.lua` rewritten: a boot list run module by module through `SafeCall` (one module failing no longer stops the others), one quiet login line (`/tmf` and `/tmf edit`; can be turned off on the home page), the report line once per version.
- **New** - `Bindings.xml`: key bindings for the settings window and the edit mode.

#### Edit mode

- **New** - `Core/EditMode/` replaces `Modules/QOL/Movers/Movers.lua` and `Core/LayoutV41.lua` (both removed): one edit mode for the whole interface, in the spirit of the unlock modes of the big UI suites. `/tmf edit` (also `layout`, `move`, `unlock`, `/tmfedit`, the button of the settings window, a key binding).
- **New** - `Catalog.lua`: about forty elements in six families (unit frames, party and raid, combat, interface, adventure, other), each with an adapter that reads and writes the module's own position record, in its 1.x shape. Positions are written first, then the frame is placed from them, so a module that re-anchors itself later lands at the same place.
- **New** - `Snap.lua`: snapping to the screen edges and centre, to the other elements' edges and centres, and to the grid, with guides; Shift moves freely, Ctrl locks one axis.
- **New** - `Movers.lua`: labelled boxes over a darkened world, drag, arrow keys (1 px, Shift 10 px, Ctrl one grid step), mouse wheel scale, right-click menu (centre, reset, hide the box, element settings).
- **New** - `Toolbar.lua`: grid and step, snapping, previews of hidden elements (target, focus, party, bosses, castbars...), filter by family, undo / redo (Ctrl Z / Ctrl Y), reset all, Cancel (puts everything back as it was), Done. The inspector gives the exact position of the selected element and lets you pin the screen corner it keeps its distance to.
- **New** - `Compat.lua`: `TomoMod_Movers` kept as a shim, so modules that registered 1.x movers appear in the edit mode without change; their old overlays are hidden while it is open.
- **New** - Combat: the edit mode closes cleanly when a fight starts (previews off, protected frames untouched in lockdown) and reopens when it ends.
- **Changed** - `Core/Forge/ForgeEdit.lua`: the CooldownForge spell bars are edit mode elements through a bridge, no longer a separate lock.
- **Changed** - `Core/Database.lua`: migration `v200EditMode` moves the two LayoutV41 preferences (pixel-perfect, grid snapping) into `editMode` and drops `_layoutV41`; positions are not touched.

#### Settings window

- **Changed** - `ConfigUI.lua` rewritten: header with search, Simple / Expert switch, Edit mode button, see-through and docking; sidebar with section icons and folding sections, setup wizard and reload buttons; footer with the active profile (switch from a menu), toasts and where you are. Search reaches every setting of every page (pages are indexed in the background on the first search). The public API (`TomoMod_Config.*`) and the page keys are unchanged; old keys and Studio routes land on their page.
- **Changed** - `Widgets.lua` and `Kit.lua` redrawn with the design system: pill switches, round slider knobs, segmented controls, chevron dropdowns, cards with an Expert badge for advanced groups, a clearer page header.
- **New** - `Panels/EditMode.lua`: the edit mode settings (snapping, grid, pixel-perfect positions, world dimming, previews), its keys, layout export and import.
- **Changed** - `Panels/Home.lua`: big actions (edit mode, wizard, profiles, what's new), the 1.x shortcuts, the frame style as three cards, modules as switches, ready-made setups, animations, quiet login, window size, help.
- **Changed** - `Installer.lua`: same steps, redrawn (progress bar, switches, buttons, style cards).

#### Animation look

- **Changed** - With the Animation look, the centered resource bars stand down: the halo already shows health, power and combo points (`ResourceBars.lua`, `AnimHUD/Core.lua`). The setting is kept, they come back with the TMF and Forever looks, and their box leaves the edit mode meanwhile.
- **New** - Frames > Animation HUD: your auras can show buffs and debuffs, or debuffs only (`unitFrames.animation.auraPlayerMode`).

#### Welcome window

- **Changed** - `Core/WhatsNew.lua` redrawn with the design system. A player coming from 1.x is offered the edit mode and the new wizard from it, once (`installer.seenV2`).

#### Auction house

- **Fixed** - `Modules/QOL/Forever/AuctionScan.lua`: the scan no longer stays stuck at 10 %. It used to wait only for `REPLICATE_ITEM_LIST_UPDATE`, which does not come when the server ignores the request (a full scan already asked for less than 15 minutes ago, by TMF or another addon such as Auctionator): the scan then ran until the auction house was closed, with the 15-minute wait already counted.
- **New** - The list is also watched every second (`C_Timer.NewTicker`): once `GetNumReplicateItems()` is above zero and holds still between two checks, it is read even without the event. A list left from an earlier request (its size noted before asking) does not pass for the new one. Event and poll share one entry point (`BeginRead`), so the list is read once.
- **New** - While waiting, the bar creeps from 10 % towards 19 %. After two minutes without the list the scan stops, the bar goes back to its last state and the chat says why (the server did not send the list; try again once the wait is over). The 15-minute wait stays counted, since the server most likely refused a request too close to the last one.
- **Changed** - `Modules/QOL/Forever/AuctionShop.lua`: the Find the reagents button sits under the recipe name (`SchematicForm.OutputText`) instead of the top right corner of the recipe page, where it covered the favourite star; it falls back to the corner when the page has no name text.
- **New** - The chat lines when a scan stops (timeout, auction house closed) in German, Spanish, Italian and Portuguese (`Locales\Locale_200.lua`); English and French stay inline.

#### Version

- **Changed** - Version 2.0.0 in both TOC files; What's new entry for 2.0.0 (with the auction house scanner fix, `wn_200_auction`) and the 2.0 interface strings in the six languages (`Locales\Locale_200.lua`).
- **New** - `Tools/wowmock.lua`, `Tools/test_shell.lua`, `Tools/run_test.lua`: a headless run of the addon in a mock client (load, login, edit mode, every settings page in both modes, search, profiles menu, welcome window, wizard, slash commands), run by `Tools/run_tests.py` and the CI.

## ####################################

## CHANGELOG 1.4.5

#### Bestiary

- **New** - `Modules/QOL/Forever/Bestiary.lua` (`TomoMod_Bestiary`), the monsters killed, per character, like the hunting log of FFXIV (`TomoModForeverCharDB.bestiary`: total, first kill, `mobs[name]` = kills, first / last kill, level range, boss "??", classification, creature type, NPC ID when readable, kills per zone; `zones[zone]` = kills, instance).
- **New** - Kill detection without the combat log (closed on Forever): deaths read on target, focus, mouseover and nameplates (`UNIT_HEALTH` then `UnitIsDead`, last look on `NAME_PLATE_UNIT_REMOVED`). A mob is known by its GUID, or by its nameplate token when the GUID is secret (instances), as in `DotKill.lua`; one death counts once. It counts only when you or your group fought it: on the threat table of you, your pet or a party member (`UNIT_THREAT_LIST_UPDATE`), targeting you or your group, hit by your spells (`UNIT_SPELLCAST_SUCCEEDED`), auto attack (`PLAYER_ENTER_COMBAT`) or auto shot (`START_AUTOREPEAT_SPELL`), your pet's target, or your target in combat. Tapped by a player outside the group (`UnitIsTapDenied`): not counted. Name, level, classification and type read while the mob is alive; nothing secret is read or compared. Critters, pets and totems left out (creature types in the six languages).
- **New** - Ranks per species: Hunter at 10 kills, Tracker at 50, Master hunter at 100. A new rank gives a notification (`Toasts.lua`, `dungeonCodex.bestiaryToasts`); clicking it opens the bestiary on the species.
- **New** - Codex: a fourth tab Bestiary in the left column (`DungeonCodex.lua`, mode `beast`). The list holds All zones, then the zones with kills, most first (kills on the plate, gold for instances). The right panel: zone, kills and species, elites / rares / bosses and date of the first kill (All zones) or share of your kills (a zone); a sort strip Most killed / Name / Level (`dungeonCodex.bestiarySort`); the species with a rank diamond (bronze, silver, gold), name tinted by classification, level, type and main zone, kill count; tooltip with the kills per zone, rank, next rank and kills left, first and last kill, NPC ID; click marks a row; mouse wheel scrolls; footer with the ranks reached. Refreshes itself after a kill while shown.
- **New** - Bestiary shared by your characters: records live account wide in `TomoModForeverAltsDB.bestiary[character]`, keyed by the full-name key of `AltItems.lua` (new `TomoMod_AltItems.MeKey()`), with class, level and ruleset. A test-build per-character bestiary (`TomoModForeverCharDB.bestiary`) moves there once. Button "This character / All my alts" at the top right of the panel (`dungeonCodex.bestiaryScope`, `me` by default): all your characters added up (same ruleset only while `altItems.sameRules` is on, as for the items), merged view cached until the next kill; header "N character(s)", species tooltip "By character" in class colours, button tooltip listing each character's kills. Each character keeps its own ranks and notifications. Forgetting a character in AltItems (`/tmfalts`) forgets its bestiary too.
- **New** - `/codex bestiaire` (or `bestiary`) opens the tab; `/codex bestiaire debug` reports every death seen, counted or not and why; `/codex bestiaire reset oui` erases the bestiary of the character played (the others stay). `TomoMod_DungeonCodex.OpenBestiary(name)`.
- **New** - Page Adventure > Dungeon codex: Bestiary card (count the monsters killed, rank notification, Open the bestiary). Defaults `dungeonCodex.bestiary = true`, `bestiaryToasts = true`, `bestiarySort = "kills"`.

#### Version

- **Changed** - Version 1.4.5 in both TOC files; What's new entry for 1.4.5 (bestiary) in the six languages (`Locales\Locale_145.lua`).

## ####################################

## CHANGELOG 1.4.4 - Release

#### Curveball, the flight game

- **New** - `Modules/QOL/Forever/Curveball.lua` (`TomoMod_Curveball`), a 3D pong in a tunnel in the spirit of the old Flash game Curveball, written for TMF (code and drawings our own: `Assets/Textures/Curveball/ball.tga`, `paddle.tga`, `glow.tga`, made by a script). Perspective projection s(z) = 1 / (1 + 3z), tunnel of 11 frames and 4 corner lines (`CreateLine`, rotated textures on a client without it), a bright frame at the ball's depth, ball with a glow, translucent blue paddle following the mouse at the mouth, red paddle at the far end.
- **New** - Rules: hitting while the paddle moves gives the ball a curve (spin bending its path, fading slowly; walls reflect it), the hit offset steers it; the computer follows where the ball heads at a speed that grows each level and curves too from level 2; 10 points per return times the level, the bonus (3000, melting 100 a second during the rally) for each ball it misses; three of its lives per level, five for you; best score and level per character (`TomoModForeverCharDB.curveball`). Left click serves, right click pauses, Escape closes.
- **New** - Flights (since handed to the flight games hub, below): on boarding a flight path (`PLAYER_CONTROL_LOST` then `UnitOnTaxi`) of at least `flightGame.minFlight` seconds (90; from the flight timer, new `TomoMod_FlightTimer.Remaining()`; a route never flown counts as long), an offer "A 3 min 20 s flight: a game of Curveball?" with Play / No thanks (or the game at once, `flightGame.autoOpen`); "Landing in N s" in the last ten seconds; paused and closed on landing (`PLAYER_CONTROL_GAINED`) or when a fight starts. `/tmfgame` (or `/curveball`) opens it anytime.
- **New** - Settings page Adventure > Flight game, now Adventure > Flight games (offer, open at once, minimum flight, sounds, size, best score, Play). On by default (`flightGame.enabled`).

#### Flight games: Gems, Solitaire, Memory

- **New** - `Modules/QOL/Forever/FlightGames.lua` (`TomoMod_FlightGames`), the hub: the flight offer moves out of Curveball. On boarding a flight of at least `flightGame.minFlight` seconds (now 60, older profiles at 90 moved to 60 once), a window "A 2 min 10 s flight: a little game?" shows one tile per game (icon, name, record, description in the tooltip) and No thanks; `flightGame.autoOpen` opens `flightGame.favorite` directly. The game chosen for a flight closes on landing (its state is kept for the session), "Landing in N s" in its title bar the last ten seconds; a fight closes every game. Shared window (`FG.Window`: bronze frame, drag bar, close, Escape, position per game in `flightGame.positions`, scale), buttons, sounds, records per character (`TomoModForeverCharDB.flightGames`). `/tmfgame` (or `/tmfjeu`) opens the choice, `/tmfgame gems | solitaire | memory | curveball` a game; `/curveball` still works. The module key `flightGame` now drives the hub.
- **New** - `Gems.lua` (`TomoMod_FlightGems`): match-3 on 8 x 8 with item icons (iron ore, gold ore, gold bar, mithril bar, star ruby, blue sapphire, huge emerald), each kind with its own cell tint. Click two neighbours or drag; a swap without a line goes back; runs of 3 / 4 / 5 and more pay 30 / 80 / 150, times the cascade combo; pieces fall and drop in with motion; the board never starts with a line nor without a move, and is shuffled when stuck; a glowing hint after 7 s. Timed mode (90 s, best score kept) or Zen (no clock, moves count); right click pauses.
- **New** - `Solitaire.lua` (`TomoMod_FlightSolitaire`): Klondike with cards drawn for TMF (`Assets/Textures/FlightGames/card.tga`, `back.tga`, `slot.tga`, suit shapes `spade` / `heart` / `diamond` / `club` tinted in game, no font glyphs; ranks A 2-10 V D R in French, J Q K in English). Drag cards or valid runs, double click or right click to a foundation, stock deals 1 or 3 (fan of three), empty stock click turns the waste over, exposed cards turn up, unlimited undo, Finish plays the rest once all is face up, sliding cards; time, moves, wins and best time per draw mode.
- **New** - `Memory.lua` (`TomoMod_FlightMemory`): pairs of class spells (twelve per class, first ranks; your class, topped up from other classes when the board needs more, or all classes), class-coloured frame and line, flip animation, the spell's name in the tooltip once seen; 4 x 4, 6 x 4 or 6 x 6; a third click turns a wrong pair back at once; best time and tries per size.
- **Changed** - Settings page Adventure > Flight games: offer, minimum flight, open my favourite at once, favourite game, sounds, size, each game's record and Play button. Curveball keeps its own window and rules.

#### Auction house scanner

- **New** - `Modules/QOL/Forever/AuctionScan.lua` (`TomoMod_AuctionScan`), written for TMF from the facts Auctionator relies on (Auctionator is "All Rights Reserved", no code taken): Forever has the modern auction house, `C_AuctionHouse.ReplicateItems()` gives every auction at once every 15 minutes, `REPLICATE_ITEM_LIST_UPDATE`, `GetReplicateItemInfo(i)` ([3] count, [10] buyout, [17] itemID, [18] data loaded).
- **New** - Panel `TomoMod_AuctionScanPanel` on the right of `AuctionHouseFrame` (TMF bronze and gold, slides in on opening): Scan button (disabled during the 15-minute wait, countdown shown), progress bar (10 % on request, 20 % when the list comes, then batches of 400 per frame, items whose data must load read again up to four times) with an eased fill and a shine sweeping across while it runs, "Last scan: 2 h 14 ago" and the number of items known. Closing the auction house stops the scan.
- **New** - Prices in `TomoModForeverAHDB` (new account-wide SavedVariable), one table per auction house (ruleset and faction on Forever, realm name otherwise): lowest buyout per unit, quantity up, time; random-suffix gear keyed "itemID:suffix" from its name against its base name. An item absent from a scan keeps its older price and date.
- **New** - Item tooltips (`TooltipDataProcessor`): "Auction house  1g 23s 45c (x12)" and the price's age (orange past two days). Page Adventure > Auction house (panel, tooltip, quantity, age, last scan, forget the prices). On by default (`auctionScan.enabled`).

#### Recipe reagents at the auction house

- **New** - `Modules/QOL/Forever/AuctionShop.lua` (`TomoMod_AuctionShop`), our own code (Auctionator and LibAHTab not copied): an "Achats TMF" tab (`TomoMod_AuctionShopTab`, `AuctionHouseFrameDisplayModeTabTemplate`) at the bottom of the auction house after Buy / Sell / Auctions. Selecting it hides Blizzard's pages (`AuctionHouseFrame:SetDisplayMode({})`), deselects their tabs and shows the page `TomoMod_AuctionShopFrame` in the auction house; a Blizzard tab or page chosen hides it again (`hooksecurefunc` on `SetDisplayMode`).
- **New** - "Find the reagents" button at the top right of a recipe page (`ProfessionsFrame.CraftingPage.SchematicForm`): the recipe's basic reagents (`C_TradeSkillUI.GetRecipeSchematic`, first item of each basic slot, `quantityRequired`) and the craft count go to the top of a shopping list (`TomoModForeverAHDB.shop`, account-wide, 14 recipes); the tab opens at once when the auction house is open, otherwise a chat line says where to find it.
- **New** - The page: recipes on the left (click to choose, x to remove), on the right the chosen recipe with the number to craft (- / +, Shift by 10) and a table Reagent / Need / Bags / Missing / Unit price / Cost (last scan price until searched), estimated total, your gold, status line. Follows the bags and your gold.
- **New** - Per line: Search (`C_AuctionHouse.SendSearchQuery`, by price) then the cost of what is missing, cheapest first, without your own auctions; commodities: Buy (`StartCommoditiesPurchase`) then Confirm with the exact price from `COMMODITY_PRICE_UPDATED` (warning if it rose more than 15 %), `ConfirmCommoditiesPurchase`; items sold whole: `PlaceBid` on the cheapest auction per unit, then the next while some are missing. Search all chains the lines. Every purchase starts from a click. Option `auctionScan.shop` (on), card Professions of the Auction house page.
- **Changed** - Everything about the auction house is expert mode only: scanner panel, scan, tooltip prices and reagents run only with `configGUI.expert`; the Auction house page is hidden in simple mode, and switching mode applies at once (`K.SetExpert` calls `TomoMod_AuctionScan.ApplySettings`, which drives `AuctionShop` too).
- **Fixed** - TMF shopping page layout (`AuctionShop.lua`): the reagent table was laid out for a wider panel than the auction house gives it, so the line button covered the Unit price and Cost columns. The number columns (Need, Bags, Missing, Unit price, Cost) are now anchored from the right edge, just left of the button (`COLS[].r`, `PlaceCell`, `NAME_R`), whatever the panel's width; the reagent name takes the space left and ends in "..." when too long (full name in the row tooltip). Button 76 wide (`BUTTON_W`), header "Prix unit." in French.
- **Fixed** - TMF shopping page texts: the "Recipes" header sat under the auction house's character portrait (moved right of it); the empty page's message ran past the right panel on one line (now wrapped inside it, 40 margins); the line note "N at the auction house price" was cut off (now "N at this price").
- **New** - TMF shopping page: the line button has a tooltip explaining its two steps (Search reads the current offers, then Buy buys what is missing at the price found).

#### Version

- **Changed** - Version 1.4.4 in both TOC files; What's new entries for 1.4.4 (Curveball, flight games, auction house scanner, recipe reagents) in the six languages (`Locales\Locale_144.lua`).
- **Changed** - What's new: the Curveball entry no longer describes its own flight offer (now the flight games hub's: `/curveball` opens it, page Adventure > Flight games); the TMF shopping entry explains the Search then Buy button. Six languages.

#### Development

- **New** - GitHub Actions CI (`.github/workflows/ci.yml`) on push and pull request: Lua 5.1 syntax check of every non-library Lua file (`luac5.1 -p`, UTF-8 BOM stripped first), XML well-formedness (`xmllint`), the regression tests, the TOC / XML load graph check (`Tools/build_release.py --check`) and critical luacheck diagnostics (221, 321, 511, 512, 521, 531).
- **New** - `Tools/run_tests.py`: runs every headless Lua harness (`Tools/test_*.lua` through `Tools/run_test.lua`, Lua 5.1 or LuaJIT, one process each, 120 s timeout), then the Python unit tests (`Tools/test_*.py`).

## ####################################

## CHANGELOG 1.4.3 - Release

#### Rares of Forever

- **Rebuilt** - `RareAlert.lua` came from TomoMod (retail) and only read minimap vignettes, which Forever's rares almost never have. It now spots a rare by the creature's ID (GUID), like RareScanner: nameplates (`NAME_PLATE_UNIT_ADDED`), mouseover, target, and vignettes when the game shows one (`objectGUID`). A creature is a rare when it is in the new database, or, outside instances and when hostile, when the game classifies it "rare" / "rareelite". Dead ones are not alerted; one alert per rare and spawn (5 min, or until it dies).
- **New** - `RareData.lua`: the 482 rares of Forever from RareScanner for Forever 1.60.1.14 (maqjav, Maggie Wazosky; credited in the file), made by `Tools/gen_rare_data.py`: English name (the client gives the localized one, `RA.Name`), level, zones with every place it was spotted from (RareScanner's overlay: often the player's position when the rare was seen by its nameplate, so a patrolling rare such as the Sewer Beast shows points on the canal banks, not spawn points), respawn window for 22 of them, event / summon flag. Dungeon rares (map IDs over 100000) are alerted inside dungeons.
- **New** - Memory per realm, account-wide (`TomoModForeverFlightDB.rares[realm][npcID] = { seen, killed, map, x, y }`): kills seen on a dead nameplate, target or mouseover (`UNIT_HEALTH` with `UnitIsDead`; never the combat log, see below); respawn text "respawns in 20 to 48 min", then "may be back (at the latest in N min)".
- **Changed** - Banner: level and "Rare" / "Rare elite" under the name; its tooltip gives what is known (seen, killed, respawn). Left click still targets with the Skull (secure macro) and sets a waypoint (the vignette's position, or the player's: the rare is in nameplate range); optional chat line with the position (`rareAlert.chat`).
- **New** - World map (MapMarkers): each zone's rares at RareScanner's best spot (`rareAlert.mapPins`), greyed while dead; hovering one gives level, last seen / killed, respawn, number of places it was spotted from ("Spotted from N places"), and draws them all on the map. Click: waypoint.
- **New** - Settings page Adventure > Rares (alert, sound, chat line, duration, size, example, reset the banner, map pins); the old tab of the legacy QOL panel is removed. `/tmfrare` lists the zone's rares with level, position and state. On by default for new profiles (`rareAlert.enabled`).

#### Alts' items (from TomoSync)

- **New** - `Modules/QOL/Forever/AltItems.lua` (`TomoMod_AltItems`), a Forever rewrite of TomoSync's scanner and tooltip: each character records its carried bags (keyring included), its own bank (`BANK_CONTAINER` and bank bags, or the character bank tabs on a newer client), its equipped gear (ammo slot counted by stack) and its mailbox (read while open). Secret counts are never summed nor saved.
- **New** - Item tooltips (`TooltipDataProcessor`, `OnTooltipSetItem` fallback): one line per character owning the item, class coloured, with the count and where it is (bags, bank, equipped, mail), then a total; at most `altItems.maxLines` characters. A lone line for the played character is skipped.
- **New** - Account-wide store `TomoModForeverAltsDB.chars[fullName]` (new SavedVariable): characters keyed by their full Forever name (the first name is shared by alts, the realm text drifts), with class, level, faction, ruleset, gold and items. Only characters of the same ruleset are counted (`altItems.sameRules`), items do not cross rulesets.
- **New** - Items mailed to one of your characters (`SendMail` post-hook, `MAIL_SEND_SUCCESS`) go into its mail count at once.
- **Not ported** - TomoSync's Warband (account) bank: retail only, Forever has none; the account bank type is never asked for.
- **New** - Settings page Adventure > Alts: sources, total line, count me too, same rules only, lines at most, item search (to the chat), list of characters with level, ruleset and gold, total gold, and "Forget this character". `/tmfalts` lists the characters, `/tmfalts <text>` finds an item. On by default (`altItems.enabled`).

#### Fishing: where to fish

- **New** - `Fishing.lua`: four tiers by fishing skill with their zones (uiMapID), from Tomo's table: 1-75 Apprentice (Elwynn, Dun Morogh, Teldrassil, Durotar, Mulgore, Tirisfal, Zephras Isle), 75-150 Journeyman (the six capitals, the Barrens, Loch Modan, Darkshore, Westfall), 150-225 Expert (Stonetalon, Ashenvale for Mystral Lake, Dustwallow Marsh; lures from 150), 225-300 Artisan (Tanaris and Feralas after Nat Pagle's quest, Felwood, the Hinterlands, Un'Goro, Western and Eastern Plaguelands). `FI.Skill`, `FI.ZoneHint`, `FI.TierFor`, `FI.TierZones`.
- **New** - World map (`MapReveal.lua`): the hovered zone's label gets a second line "Fishing 150-225 (Expert)", red when the skill is too low, yellow when right, grey when outgrown; only when the character knows Fishing (`fishing.zoneHints`, on). Works with the zone levels off too.
- **New** - Weapons back after fishing (`fishing.rearm`, on): the main and off hand held before the pole (noted on `PLAYER_EQUIPMENT_CHANGED`, kept per character in `TomoModForeverCharDB.fishingWeapons`) are equipped again (`C_Item.EquipItemByName` by item ID: the global one is gone on this client, and a link saved before the item was cached has no name; off hand 0.4 s later) once the line is in and the player has been more than `rearmDistance` yards (10) from the last cast spot for `rearmDelay` seconds (3), using `UnitPosition`; at once when a fight starts (`PLAYER_REGEN_DISABLED`, or a cast broken in combat; `fishing.rearmCombat`); after two idle minutes when the game gives no position. A weapon equipped by hand in the meantime cancels it. Options in the Fishing key card.
- **New** - Settings page Adventure > Fishing, card "Where to fish": the option, your skill and the zones advised for it, and the four tiers.

#### DoT finish (idea from Does It Die)

- **New** - `Modules/Interface/Shared/DotKill.lua` (`TomoMod_DotKill`), written for what Forever lets an addon see (as DoesItDiePlus found): no combat log, enemy health, auras and hit amounts (`UNIT_COMBAT`) secret in combat. Lua never reads nor compares any of them.
- **New** - DoTs followed from the player's own casts (`UNIT_SPELLCAST_SUCCEEDED`): damage, interval and duration read from the spell description in the six languages ("N damage over D sec", "N damage every T sec for D sec", upfront hit "14 to 22 ... and an additional N over D"); 2 s interval for Curse of Agony, Rupture, Rip, Insect Swarm, Holy Fire and Fireball by name; finishers listing several sizes and heals ("Heals ... damage over") left out. Refresh restarts the DoT; a dead unit, a removed nameplate (when tracked by plate) and the end of the fight drop them. Mobs keyed by GUID, by nameplate token when the GUID is secret (instances), else "target".
- **New** - Secret-safe drawing: the shade is a reverse-filled StatusBar on the health bar's scale (max = `UnitHealthMax`, passed straight to the widget), anchored to the end of the health fill and clipped to the bar, with a thin edge where health will stop; the skull rides the fill end of a 10000 px bar (max = `UnitHealth`, value = pending) seen through a skull-wide clipped window beside the bar, so it shows only when pending reaches the health (pulsing). Target only: "-1.2k". TMF's target frame and nameplates (`TomoMod_Nameplates.PlateForUnit`) or the game's.
- **New** - Learning after each fight from Blizzard's damage meter (`C_DamageMeter`, readable once out of combat, retried for 10 s): the real total of each DoT, less its upfront hits, over the ticks its description predicted, gives a factor per spell (0.5 to 3, older fights weighted at most 20 ticks), kept per character in `TomoModForeverCharDB.dotKill` (v2; older tables dropped). Until then the shade is short, never long.
- **New** - Settings page My frames > DoT finish (target, nameplates, skull, pulse, amount, colour, opacity, forget what was learnt). `/tmfdot` lists the factors and running DoTs, `/tmfdot reset`. On by default (`dotKill.enabled`).
- **New** - Expert mode only, like the TMF action bars: DoT finish runs when it is on AND the settings window is in expert mode (`configGUI.expert`, `DK.Expert`, `DK.IsActive`). In simple mode nothing is drawn and no event is listened to, the My frames > DoT finish page is not listed nor found by the search (`visible`, falls back to the target page), and `/tmfdot` only says it is an expert-mode feature. Switching the mode starts or stops it at once (`K.SetExpert` calls `TomoMod_DotKill.ApplySettings`).
- **Fixed** - DoT finish rebuilt on casts, descriptions, secret-safe bars and the damage meter: reading an enemy's debuffs in combat throws "Auras cannot be accessed when secret while tainted" on Forever, and `UNIT_COMBAT` gives no amount in combat, so the debuff and percent-health readers of the first fix saw nothing in a fight.
- **Fixed** - No combat log anywhere: registering `COMBAT_LOG_EVENT_UNFILTERED` is protected on this client and raised "[ADDON_ACTION_FORBIDDEN] TomoModForever: UNKNOWN()" when DoT finish started (`pcall` does not stop it). Rares of Forever notes kills through `UNIT_HEALTH`. The per-character table of the test builds (`TomoModForeverCharDB.dotKill`) is dropped by `/tmfdot reset`.


#### Threat bar for the TMF and Forever looks

- **New** - `Modules/Interface/Shared/ThreatBar.lua` (`TomoMod_ThreatBar`): the Animation HUD's threat gauge (`AnimHUD/Signs.lua`) as a plain horizontal bar for the TMF and Forever looks, which have no halo. Same rules: shown in combat against an attackable target when someone else could hold it (in a group or with a pet out), from `UnitDetailedThreatSituation`; green, yellow from 70 %, orange above the tank, red "AGGRO" when it is on you, pulsing faster at the alarm. Tank mode (`threatBar.tankMode`) reads it the other way round: green while you hold the target, "SLIPPING" when someone gets above you, "LOST" when it left you. Secret threat values are never compared (full bar, no percentage).
- **New** - Expert mode only, like DoT finish: it runs when it is on AND the settings window is in expert mode AND the unit frames use the TMF or Forever look (`TB.IsActive`; the Animation look keeps its own gauge). `K.SetExpert` and the look selector call `TomoMod_ThreatBar.ApplySettings`, so it follows at once.
- **New** - Settings page Frames > Threat bar (listed in expert mode with the TMF or Forever look only): show the bar, tank mode, reset its position. Movable in Layout mode (Movers entry "Threat bar", `threatBar.pos`); below the character by default. Module `threatBar` in the registry (`mod_threatBar`), on by default.

#### Diagnostics: /tmf perf

- **New** - `Core/Perf.lua` (`TomoMod_Perf`), loaded first: per-module CPU figures, which the game's profiler cannot give (one figure per addon). `/tmf perf on` starts measuring (no reload; kept across a /reload), `/tmf perf` prints the costliest modules (total, calls, worst), the worst spikes and the costliest functions among those measured, and the slowest initialisations; `/tmf perf off`, `/tmf perf reset`.
- **New** - What is measured: each module's `Initialize` (`Init.lua`, `PF.Init`) and any function a module wraps itself with `PF.Wrap(module, label, fn)` (one extra call and one test while the measure is off). No global of the game is ever replaced, not even for a moment (see the fix below).

#### Fixes from the first diagnostics report

- **Fixed** - Performance, from a player's /tmf perf report (old build): the TMF chat held about 20 chrome textures per chat window at alpha 0 with a `SetAlpha` hook, and Blizzard's chat fade calls `SetAlpha` all the time (15.7 million hook calls, the costliest thing in TMF). Those textures are now parked on a hidden frame (`ChatRenderer.lua`, `Park` / `Unpark`; put back with their own parent on restore); the text, scroll bar and button frames keep the alpha lock.
- **Fixed** - Performance: the `FCFDock_UpdateTabs` hook rescanned every chat window on the next frame each time Blizzard updated the dock tabs, which was every frame (136 000 rescans). It now rescans only when the dock changed: its windows, their order or the selected one (`ChatBridge.lua`).
- **Fixed** - Performance: looting with full bags redrew every bag slot on each `BAG_UPDATE_DELAYED` (10 to 12 ms, the worst spikes), on top of BagBridge's own redraw. Triage now redraws the bags only when the number of loot / bag pairs changes, once on the next frame, and on loot close only when there were pairs (`Triage.lua`).
- **Fixed** - Performance: the XP bar's `OnUpdate` ran every frame; it now runs only while something moves (glide, "+xp", timed show) and stops itself (`EdgeXP.lua`, `XP.Wake`). The GCD bar hides when shown idle instead of running its `OnUpdate` for nothing (`Castbar.lua`).
- **Fixed** - Hunter: "ADDON_ACTION_BLOCKED Frame:Show()" every few seconds in combat. The feed holder (parent of the secure Feed button) was anchored to the ammo button, which made the ammo button protected; it is now anchored to the kit's frame, and the ammo button shows and hides freely in combat.
- **Fixed** - "Binding header TOMOMODFOREVER was attempted to be loaded more than once": the Feed binding repeated the header already declared by the fishing binding.
- **Fixed** - /tmf perf tainted the game (CompactUnitFrame "secret number while execution tainted by TomoModForever", combat log `ClearEventFilters` / `AddEventFilter`, `SetPreferredGamepadInteractTarget`): the first builds swapped `CreateFrame`, `hooksecurefunc`, `C_Timer.*`, `TooltipDataProcessor.AddTooltipPostCall` and `LoadAddOn` while TMF's files loaded, at every login even with the measure off, then put the originals back. A global written by addon code stays tainted for the whole session, so the game's secure code calling it afterwards was tainted. All of it is gone: no wrapped global, no load or login window (`PF.EndLoad`, `PF.BeginInit`, `PF.EndInit` are kept as no-ops); the automatic per-frame measure of `OnEvent` / `OnUpdate` / timers goes with it.

#### Battleground timers (idea from Capping)

- **New** - `Modules/QOL/Forever/BGTimers.lua` (`TomoMod_BGTimers`), written for TMF from the game facts Capping documents (Capping is "All Rights Reserved", no code taken). Nothing runs outside battlegrounds: the battleground events are registered on entering one (instance type "pvp": Arathi Basin 529/2107, Alterac Valley 30, Warsong Gulch 489/2106, Darkspear Islands 2997) and dropped on leaving, bars cleared.
- **New** - Captures: `AREA_POIS_UPDATED`, a POI turning to its contested icon (graveyard 4/14, tower 9/12, mine 17/19, lumber mill 22/24, blacksmith 27/29, farm 32/34, stables 37/39, market, ruins, shrine) starts a bar in the colour of the side taking it, 60 s in Arathi Basin and Darkspear Islands, 300 s in Alterac Valley on Forever; it goes when the icon changes again. Nodes already contested on entering are skipped (time left unknown).
- **New** - Flags back after a capture (`CHAT_MSG_BG_SYSTEM_*`, "captured the" in the client's language): 12 s in Warsong Gulch, 23 s in Darkspear Islands.
- **New** - Expected final score: Forever's Arathi Basin from widgets 7467 (scores) and 1645 (bases), each side ticking on its own (+10 every 12/9/6/3 s for 1-4 bases, +30 every second for 5), rounded to tens; Darkspear Islands from the gain and period of widget 7467 (no forecast on a flag-capture jump).
- **New** - Own bars (sorted by end, faction colours, POI icons), movable with the layout mode; a left click says the bar in the battleground chat. Page Adventure > Battlegrounds (captures, flags, final score, width, height, size, stack upwards, preview). On by default (`bgTimers.enabled`).

#### Hunter: ammunition and pet meals

- **New** - `Modules/QOL/Forever/HunterKit.lua` (`TomoMod_HunterKit`), two buttons side by side (`TomoMod_HunterKit`, movable with the layout mode, `hunterKit.scale`, `hunterKit.position`).
- **New** - Ammunition: the icon of the ammo slot's item (or of the thrown weapon) and `GetInventoryItemCount` short ("1,2K" in French, "1.2K" otherwise; exact under 1 000); orange under twice `hunterKit.ammoLow` (200), red under it; a greyed arrow and 0 when a bow, gun or crossbow has nothing to shoot. Tooltip out of combat: the item and the exact count. Hunters, or every class with `hunterKit.ammoAllClasses`.
- **New** - Feed button (`TomoMod_HunterFeed`, secure macro "/cast Feed Pet, /use bag slot", key binding "Feed your pet"): shown out of combat when the pet is not happy (`C_PetInfo.GetPetHappiness` below 3, or unknown), hidden in combat by a state driver; the food's icon and count, a glow (stronger when unhappy), then the 20 s meal counted down after Feed Pet succeeds. A raid-warning once when the pet stops being happy (`hunterKit.feedWarn`).
- **New** - Food choice: the diet from `C_PetInfo.GetPetFoodTypes` (names matched in six languages), a built-in table of common foods (vendor food of every level, usual raw and cooked meat and fish), then the pet's own answers per diet kept per character (`TomoModForeverCharDB.petFood`: eaten first, refused "doesn't like that food" never again), other food and drink tried last. Never food 30 levels or more below the pet; full-effect food first, then the lowest level and the smallest stack. `/tmffeed` prints the diet, mood and pick; page Adventure > Hunter (forget the learnt foods).

#### Hunter pet: loyalty and diet

- **Fixed** - Pet happiness tooltip (pet frame): the diet now shows. Forever keeps the food list in `C_PetInfo.GetPetFoodTypes` (a table), like the happiness in `C_PetInfo.GetPetHappiness`; only the old global `GetPetFoodTypes`, absent on this client, was asked.
- **New** - Same tooltip: the loyalty level (`C_PetInfo.GetPetLoyalty`) with its trend from `GetPetHappiness`'s third value, "falling: feed it" in red or "rising" in green. `/tmf pethappy` also prints both calls. API facts confirmed by Blackthornes Pets (all rights reserved, no code taken).

#### Version

- **Changed** - Version 1.4.3 in both TOC files; What's new entries for 1.4.3 (rares, alts, where to fish, weapons back after fishing, DoT finish, threat bar) in the six languages (`Locales\Locale_143.lua`).

## ####################################

## CHANGELOG 1.4.2

#### Instance briefing

- **New** - Entering a dungeon or raid opens a small window with its quests for the player's faction (`DungeonCodex.lua`, `TomoMod_CodexBriefing`): in the quest log (chain step included), to take (giver and where, from DungeonQuestPlaces), locked behind a prerequisite (its title); done quests only counted in the summary line. Up to 8 rows, then "and N more: see the codex". Open the codex goes straight to the dungeon's Quests tab (`DC.OpenQuests`); Close, the cross or Escape close it. Titles and states refresh as the server sends them; when nothing is left, the window closes.
- **New** - The instance comes from the game (`GetInstanceInfo` instance ID, matched through `DungeonMapData`); the floor narrows the wings that share one instance (Scarlet Monastery, Dire Maul); otherwise every wing of the instance is listed. The instance name against the codex is the fallback. The codex raids are added to `DungeonMapData.codex` (their map in the codex too).
- **New** - Placed beside the objective tracker (TMF's, else Questie's, else the game's): on its left when the tracker sits on the right half of the screen, on its right otherwise, top edges level; middle right of the screen with no tracker.
- **New** - Only when something is left to do, once per visit (`dungeonCodex.lastBriefing`: a /reload inside does not reopen it; a new wing or a new visit does). Option `dungeonCodex.instanceBriefing` (on) in Adventure > Dungeon codex, with "Show an example" (the closest dungeon to your level with quests left).

#### Objective tracker: party progress

- **Fixed** - The group lines of the quest tooltip only said whether a member had the quest, unless both ran TMF and its addon messages got through. They now read the game's own party progress first (`C_TooltipInfo.GetQuestPartyProgress(questID, true, true)`, what Blizzard's quest tooltip shows): every member's objectives ("Wolf Pelt 3/8"), "Ready to turn in" when all are met, or the game's status line. A member's name line opens their block; colour codes and icons are stripped (`OT.GamePartyProgress`). When the game's lines name no member TMF can match, they are shown as they are. TMF's own exchange (PartyQuests.lua) stays the fallback, then "On this quest" / "Not on it".
- **Changed** - Quest item buttons: new "Automatic (side with room)" choice, now the default (`itemSide = "auto"`, `OT.ItemSide`): left of the tracker when it sits on the right half of the screen, right of it otherwise. Worked out at each out-of-combat layout, and again after the tracker is dragged. Profiles still on the old default "left" move to "auto" once (`_migrations.otItemSideAuto142`); a forced "right" is kept, and "left" chosen again sticks. Label `opt_ot_item_auto` in the six languages.

#### Boat, zeppelin and airship times

- **New** - Timetable of the 13 routes (`TransportTimesData.lua`, made by `Tools/gen_transport_times.py` from ShortestPathForever's Data/Routes.lua, cjber, GPL-3.0, itself from wago.tools TaxiPathNode build 1.60.1.71139 and the CMaNGOS mangos-classic transport model; credited in the file): loop length, arrival and departure at each stop, and the path frames.
- **New** - Learning from a ride (`TransportTimes.lua`): every second, outside instances and taxis, the player's world position (`UnitPosition`) moving at 12 yd/s or more is matched to each route's path (40 yd); the moments of the loop it gives, set against the server clock (`GetServerTime` with the `GetTime` fraction), are fitted into one epoch (samples agreeing within 8 s over 30 s at least, 10 samples, the winner 1.25 times ahead of the next route: Menethil's two Auberdine boats share their first leg). Same method as ShortestPathForever, written for TMF. Saved account-wide in `TomoModForeverFlightDB.transport[route] = { epoch, seen, src }` (untouched by "Forget all times"); a chat line the first time a route is learnt. A ride ends after 30 s without moving on a route, or on a loading screen.
- **New** - Group sharing (prefix `TMFT`, `1A|route|epoch|seen`): a learnt route is sent when found and when refined at the ride's end; everything known from the last 7 days goes out when someone joins; the newest sighting wins. ShortestPathForever's saved timetables (`ShortestPathForeverDB.anchors`) are read when they are newer.
- **New** - Map: the tooltip of each dock (MapMarkers) lists its departures with a ticking countdown: "docked, leaves in 0:45", "arrives in 2:31", or "time unknown: ride it once"; faction of each route; "~" on a time over a day old (a server restart may have shifted it). `MM.ZoneName` names destinations.
- **New** - Near a dock (90 yd, not in an instance or on a taxi), a small bar in the flight timer's style lists the departures for your faction with a countdown and a progress line; it hides when you walk away. Movable with Layout mode (Movers entry). `/tmfboat` prints every route, whether it is known, from where (ride, party, spf), how old, and a ride in progress.
- **New** - Options in Flight timer > Boats and zeppelins: `flightTimer.transportTimes`, `transportBar`, `transportShare` (all on), `transportPos`.

#### Gathering tooltips

- **Fixed** - Hovering a unit in the world raised "bad argument #1 to 'UnitLevel' (Secret values are only allowed during untainted execution)" (`GatherTips.lua`, skinning line): the unit token from `GameTooltip:GetUnit()` can be a secret value there. It is now filtered (`issecretvalue`), "mouseover" is used instead, and `UnitLevel` runs under `pcall`.

#### Version

- **Changed** - Version 1.4.2 in both TOC files; What's new entry for 1.4.2 in the six languages (`Locales\Locale_142.lua`).

## ####################################

## CHANGELOG 1.4.1 - Release

#### TMF action bars

- **New** - TMF's own action bars (`Modules/QOL/Skins/ActionBarLayout.lua`, `TomoMod_ActionBars`), idea taken from AishCore (Aishuu) and written for TMF: no button is created, Blizzard's buttons (bars 1 to 8, pet, stances, shaman totems) move into secure TMF bars (`TomoMod_ActionBar_<key>`, `SecureHandlerStateTemplate`). Spells, cooldowns, range, procs, keybinds, drag and drop and quick keybind mode stay Blizzard's untainted code. Action pages are written from the secure environment only (`Execute`, `_onstate-page`), so a click is never tainted. Everything that moves a button waits for the end of combat.
- **New** - Expert mode only (`AB.IsEnabled()` = `barSkin.layout.enabled` and `configGUI.expert`): in simple mode the bars stay Blizzard's and only keep the skin; the TMF bar cards are expert cards. Switching the window to simple mode while the bars are TMF's hides them and asks for a /reload (simple-mode message); back to expert before reloading, they come back. `K.SetExpert` re-applies the bars.
- **New** - Per bar: shown or not, size, button count, buttons per row, spacing, empty slots always shown, first row at the bottom, bring a lost bar back. Totem bar: Blizzard's arrangement kept, size and place only. Settings in `barSkin.layout` (follows the profiles).
- **New** - Sets of bars, like AishCore's groups (`barSkin.layout.groups[id] = { name, settings }`, `bars[key].group`): size, button count, buttons per row, spacing, empty slots and row order are shared, position and on / off stay per bar. `AB.NewGroup(key)` makes a set from a bar's settings with every bar attached to it; joining takes the set's settings, leaving keeps them, an emptied set is deleted. The GUI writes to the set (`AB.SettingPath`) and lists the other members.
- **New** - Attached bars (`bars[key].attach = { to, side, gap, off }`): anchored to the target bar (above, below, left, right, gap and offset), so it follows its moves and size changes. Layout mode magnet, bars 1 to 8 only (pet, stance and totem bars neither stick nor get stuck to; they can still be attached by hand): a bar dropped within 16 px of another one's edge sticks to it (centred under 10 px of offset) and joins its set if it has none; dragged away, it is free again. Loops are refused (`AB.CanAttach`). The first turn-on attaches the bars 1 to 8 Blizzard had stacked (edges within 8 px). GUI: Attached to, Side, Gap, Offset.
- **New** - First turn-on reads Blizzard's bars (position, icon count, rows, padding, size, shown bars): the screen looks the same right after. Off by default; turning it off gives Blizzard's bars back after a /reload (popup).
- **New** - Bar 1 paging like Blizzard's (forms, stealth, possess, shift + wheel / number). Bars hidden in pet battles and vehicles, pet bar without a pet, stance bar without forms. Empty slots show while a spell or item is dragged.
- **New** - Bars move with TMF's Layout mode (`/tmf layout`, new Movers entry and cog route to the Action bars page).
- **New** - Stands down when Bartender4, Dominos, ElvUI or AishCore's action bars are there (message in the page).
- **Changed** - The mouseover / combat fade of ActionBarSkin works on TMF's bars once they are on (`ABS.BarFrame`), totem bar included.
- **Changed** - `ActionBarSkin`: `ABS.Refresh()` is the skin pass alone (events, after a re-layout); `ABS.ApplySettings()` = skin pass, then TMF bars (profile load).

#### Forever ornate skin and animations

- **New** - Skin "Forever ornate" (first tile): bronze and gold frame with corner studs, soft golden halo fading in under the mouse. Textures `Assets/Textures/ActionBars/ornate_frame.tga`, `ornate_glow.tga`, `shine.tga`, made by `Tools/gen_bar_textures.py`.
- **New** - Ready shine (`barSkin.readyShine`, on): a golden band sweeps across the icon when a cooldown longer than the GCD ends (cooldown `SetCooldown` / `OnCooldownDone` hooks, our textures only). Halo and shine follow General > Animations (none: off, reduced: shine only).
- **Changed** - The cooldown swipe is anchored to the icon (inside the border); the original anchors come back when the skin is turned off.

#### Map: transports and zone levels

- **New** - Boats, zeppelins and airships: the hand-entered table of 9 Classic docks (`MapMarkers.lua`, `TRANSPORTS`) is replaced by every transport path of Forever's TaxiPathNode table (build 1.60.1.71139), stops in world yards (`MM.ROUTES`). New for Forever: Stormwind - Darkshore, Steamwheedle Port - Powderfuse Port (Riverglades), Menethil - Southshore - Auberdine (new Southshore dock), the airships Alterac Mountains - Zephras Isle and Mulgore - Zephras Isle; also the Classic Feathermoon ferry and Rut'theran - Auberdine boat, missing before. List cross-checked with KW Boats And Zeppelins (Krool) and OpenMap (credited in the code).
- **New** - Stops within 100 yards are one dock (`MM.Docks`): the Grom'gol, Orgrimmar and Undercity towers each show one pin with both destinations. The client places each dock on the shown map (`C_Map.GetMapPosFromWorldPos`) and names the destination zones (`C_Map.GetMapInfoAtPosition`), so the tooltip is in the player's language. Airship pin kind added.
- **New** - Zone levels on the world map: Zephras Isle 1-12, Riverglades 35-45, Mount Hyjal 60 (`MapReveal.lua`), used when the game gives no range. Shen'dralas has no settled range yet: only the game's own.
- **Checked** - Flight points: TMF's flight data (build 1.60.1.70862) already has every node and path of Forever, newer than OpenMap's (70245); nothing to add.

#### Dungeon codex: game entrances and raids

- **New** - `D.game` (`DungeonCodexData.lua`): the entrance of 41 of the 43 codex entries from the game's own tables (instance entrances and Group Finder data, builds 1.60.1.70245 / 70888), as a world position `{ continent, x, y }` or a spot on a map `{ map = uiMapID, x, y }`, cross-checked with OpenMap (credited in the file). `DC.GamePos` puts it on the codex zone map through the client (`C_Map.GetMapPosFromWorldPos` / `GetWorldPosFromMapPos`), or on its own map when it falls off the zone (Ruins of Lordaeron on the Undercity map); answers are cached.
- **Changed** - `DC.Entrance` order: your `/codex set` override, a `guide` position or a deliberate way-in point (`usePos`: Blackrock Mountain wings and raids, Stratholme's two gates), the game's entrance (new source `game`, labelled in the detail panel), then the approximate one. Most "approx" dungeons now point at the real entrance; Krol'dok Stronghold, Blackmaw Hold and Shaper's Terrace get one (their "not placed yet" notes go). Riverglades gets its uiMapID (2548).
- **New** - 8 raids (`raid = true`, `size`): Molten Core, Blackwing Lair, Onyxia's Lair, Zul'Gurub, Ruins of Ahn'Qiraj, Ahn'Qiraj Temple, and Forever's Hyjal Summit (20) and Barrow Deeps (10), level 60, with routes for each faction; the two Forever raids open on 9 December and have no entrance yet (`/codex set hyjal`, `/codex set barrow`). Zones Silithus and Mount Hyjal (2482) added. Detail panel tag "Raid (N players)"; the map markers already draw raids with the raid icon.
- **New** - `/codex compare`: for each entry, the data file's position and the game's entrance, the gap in yards (green under 25, yellow under 80, orange beyond) and which one the codex uses; to settle the Hall of Thanes (16 % apart), Excavation Site (9 %) and Ruins of Lordaeron in game.
- **Fixed** - The Stockade: levels 24-32 (the game's group finder), was 25-29.

#### Quest dialogue

- **Fixed** - Reward tooltips opened above the hovered card, over the quest text and the other reward (`ANCHOR_RIGHT` on a half-window-wide card). They now open beside the dialogue window, level with the card: on the right when the screen has room, on the left otherwise (`DialogueRewards.lua`, `PlaceTooltip`).

#### Keybinds

- **Changed** - `/kb` opens Blizzard's quick keybind mode (falls back to the keybinding settings); Keybinds button in Action bars.

#### Version

- **Changed** - Version 1.4.1 in both TOC files; What's new entry for 1.4.1 in the six languages (`Locales\Locale_141.lua`).

## ####################################

## CHANGELOG 1.4.0b

#### Dungeon maps

- **New** - Maps of the 9 new WoW: Forever dungeons, by **Santiago Reyes** (Atlas de Azeroth: Forever, https://sreyesmaps.com/), used with his permission: The Hall of Thanes, Ruins of Lordaeron, Excavation Site: Wetlands, City of Dalaran (and The Underbelly), The Drowned City (and Atal'Byzal), Krol'dok Stronghold, Alcaz Prison (and Maximum Security), Blackmaw Hold (and its five depths), The Shaper's Terrace. 17 floors in `Assets/Textures/DungeonMaps/Reyes/` (his watermarked versions, unchanged, `CREDITS.txt` beside them), with the bosses, rares, notes and passages of the ForeverDungeonRoutes routes (MIT). His name and site are shown under each of his maps. Every dungeon of the codex now has a map, the codex Map button works for all 35, and the map key opens them inside these dungeons too. They need no tiles from the client, so they also show on the Russian, Spanish (Mexico) and Italian clients.
- **Changed** - Codex: the Map button's tooltip on a dungeon without a map no longer speaks of a missing permission; it only says no map is available yet (no codex dungeon is left without one).
- **Changed** - `Tools/fdr_extract.js` also reads the `Pictures.lua` of ForeverDungeonRoutes; `Tools/gen_mapdata.py` maps the 9 new Forever dungeons to their routes and writes `img` floors (`floors[id] = { n, img }`, id = 1000000 + map ID * 10 + level) beside the tiled ones. `newForever` is empty.
- **Fixed** - Wailing Caverns map: the game's map is the one from patch 4.1, drawn after the eastern maze was cut out, so Lord Pythas, Skum and the Deviate Faerie Dragon stood on empty parchment. WoW Forever has the whole original cave: TMF now shows Blizzard's own full map from before that patch (`Assets/Textures/DungeonMaps/WailingCavernsFull.tga`, English labels), every pin in its room. It needs no tiles from the client, so it also shows on the Russian, Spanish (Mexico) and Italian clients.
- **Fixed** - Dungeon maps: hovering a passage to another floor raised a Lua error ("bad argument #2 to 'format'", `DungeonMap.lua:277`) since 1.3.9: the tooltip read the pin's FontString (`p.label`) instead of the passage's name (`p.name`).
- **Fixed** - Dungeon maps: pins that covered each other (Zul'Farrak: Nekrum and Sezz'ziz on the pyramid, Hydromancer Velratha under Gahz'rilla and Dustwraith) are pushed apart until they sit side by side; zoomed in, they are back on their own spots. Applies to every map.

#### Version

- **Changed** - Version 1.4.0b in both TOC files; What's new entry for 1.4.0b in the six languages (`Locales\Locale_140.lua`).

## ####################################

## CHANGELOG 1.4.0

#### Dungeon maps and codex

- **New** - World map shortcut (`DungeonMap.lua`, `dungeonCodex.worldMapShortcut`, on by default): inside a dungeon or raid that has a map in the codex, the world map key (M) opens the TMF map of that dungeon on the floor you are on; pressed again, it closes it. Out of combat only (in combat the game's map opens as usual); dungeons without a TMF map (the new Forever dungeons for now) keep the game's map. The dungeon is found by the game's map, then by instance ID.
- **New** - The shortcut follows the map key itself (`ToggleWorldMap`) rather than the map's opening, so it also works where the game refuses to open its map in the dungeon (M or L used to show no map at all there). With the game's map opened by the "World map" button, M simply closes it. The quest log (L) and quests opened from the tracker are never taken and open as usual. Should the TMF window fail to show, the game's map comes back and the error goes to Diagnostics: the map key never leaves the player without a map.
- **New** - "World map" button in the map window's title bar: opens the game's map even where the shortcut applies.
- **New** - First time the map key opens a TMF dungeon map, one chat line says where the window comes from, how to reach the game's map and where the option is.
- **New** - Option in Adventure > Codex > Settings.
- **Fixed** - Codex: The Stockade entrance moved to its real place in Stormwind (50.8, 66.9, checked in game; it was the Classic guess 40.5, 55.9).

#### Colour of the Forever patterns

- **New** - The Forever patterns (moulding, filigree corners, crest, title plates, button settings, gem dividers, thin edges) can be tinted: Forever (bronze and gold, the textures as drawn), Gold, Black or Class colour. Grey variants of the metal pieces (`Assets/Textures/Forever/*_g.tga`, `Tools/gen_forever_grey.py`) take the colour; the leather and the glows keep theirs.
- **New** - `ForeverChrome.lua`: tint groups. Every metal piece belongs to a group ("chat", "minimap", "meter", "installer") and `FC.SetGroupTint(group, mode)` tints the whole group at once; `FC.Track`, `FC.TrackLine`, `FC.LineColor`, `FC.GroupLine`.
- **Changed** - Chat: Skins > Chat > Appearance > Pattern colour (`chatV4.chromeColor`). Tab and input edges follow the colour.
- **Changed** - Minimap: the border choice is now the colour of the Forever patterns, for every choice (Forever, Gold, Class colour, Black); the info panel plates follow. The plain border only remains without the Forever look.
- **Changed** - Damage meter: Pattern colour (Forever skin) in Appearance, under the skin (`foreverColor`).

#### Installer

- **New** - Installer step "Your look", right after the setup choice (both paths, so the archetype preset never overwrites it): unit frame style as three cards (TMF, Forever, Animation) and the colour of the Forever patterns (Forever, Gold, Black, Class colour) with a live tinted preview. The colour is written to the chat, the minimap and the damage meter at once (the meter moves to its Forever skin, bar settings kept) and shows behind the installer on click; the frame style follows at the reload. The recap names the look chosen.

#### Settings window: simple mode

- **Changed** - Interface > General and Interface > Skins now follow the simple / expert switch like the card pages. Simple mode keeps the essentials and ends each page or tab with the usual "N advanced groups hidden" card and its button. Hidden in simple mode: General: minimap indicators, addon button collector, Blizzard combat text, cooldown manager visibility. Skins > Chat: fine transparencies, sidebar size and buttons, copy window. Skins > Bags: slot spacing, pinned and recent items. Skins > Objective tracker: zone order, completed quests apart, auto-fold, hide done objectives, hide when empty, the finer look options and the font sizes (kept: display, sort, group by zone, max quests, level, progress bar, width, background). Skins > Tooltips: border opacity and colours, guild name colour, guild rank, realm, target, score, mount, speed, location and inspect lines.
- **Changed** - Expert mode only, left out of the sidebar otherwise: Tools > Diagnostics, Adventure > Graphics, Adventure > New ranks. The sidebar follows the switch at once; a page that leaves the list sends you to a neighbour.
- **New** - `K.AdvancedNotice` (the notice card, shared), `TomoMod_Config.RelayoutNav` (called by `K.SetExpert`; the header button follows a switch made from a page's notice).
- **Removed** - The cards' entrance animation (each card rising into place one after another when a page opens): players found it shaky. `K.PlayEntrance` stays as a no-op.

#### Resource bars

- **Fixed** - The centred power bar now glides and leaves the pale spent trail like the unit frames' power bar (seen only on the Forever frames until now). Its smoothing was a Lua lerp that stood still on the secret values `UnitPower` returns; it uses the engine's easing now (`Enum.StatusBarInterpolation`), the lerp staying as a fallback. The trail drains 0.4 s after mana or energy is spent and follows the unit frames' "Pale trail" option and the animation setting; a new power type (druid form) snaps.

#### Quest dialogue

- **Fixed** - Rewards with money (quest details): Lua error "attempt to call a nil value" (`DialogueRewards.lua:390`). Forever has no global `GetCoinTextureString`; the money now goes through `TomoMod_Utils.Money`, which tries `C_CurrencyInfo`, then the global, then draws gold, silver and copper with the game's coin icons. The outfit preview on ctrl-click is guarded too.
- **Fixed** - The NPC's choices could be drawn over the last lines of a long text: the text was measured before the game had wrapped its lines. The larger of the two measures is taken, and the page is laid out again on the next frame.

#### Fixes and audit

- **Fixed** - Diagnostics: the hook that keeps Blizzard's Lua error frame closed while TMF shows the errors kept closing it after TMF gave it back, until the next reload. Hooked once, acting only while suppressed.
- **Fixed** - Nameplates: the nameplate CVars (friendly plates, overlap, insets) were written even in combat (zoning in combat, settings changed in combat), where the game blocks them. `SafeSetCVar` writes them at once out of combat, otherwise when the combat ends.
- **Changed** - Resource glow: the poller sleeps while the game targets no object and wakes on PLAYER_SOFT_INTERACT_CHANGED (it ran every 0.15 s all the time).
- **Changed** - The unit frame elements namespace was a bare global (`UF_Elements`), open to clashes with other addons: now `TomoMod_UFElements`.
- **Checked** - 349 Lua files parse; no stray globals left (besides `GetMinimapShape`, which the minimap must provide); no lowercase global read that would be a forgotten local; every file the TOC and XML files list exists and none is left out; no locale key used without a definition; every saved list is capped (fight history, benchmarks, error log, chat history); the large locale files only build the active language; fast tickers stop when idle.

#### TOC

- **Changed** - `TomoModForever.toc` lists only the libraries, the localisation engine and the six language files, then one XML per block: `Locales\Locales.xml` (strings added by each update, Locale_1xx, GUI, Compat), `Core\Core.xml` (Utils to Init, the options loader, the TUI compatibility layer), `Modules\Interface\Interface.xml`. Same 306 files in exactly the same load order (checked by expanding both). A new `Locale_1xx.lua` goes in `Locales\Locales.xml`.
- **Changed** - Version 1.4.0 in both TOC files; What's new entry for 1.4.0 in the six languages (`Locales\Locale_140.lua`).

## ####################################

## CHANGELOG 1.3.9

#### Dungeon and raid maps (new)

- **New** - `Modules/QOL/Forever/DungeonMap.lua`: the map of every classic dungeon and raid (23 dungeons, Upper Blackrock Spire on the game's Blackrock Spire floors, 8 raids) in a Forever window: instance list (dungeons, then raids), floor buttons, the game's own map art (twelve tiles by file ID, nothing shipped), bosses numbered in route order, rare and optional ones as diamonds, route notes as pins, passages to the other floors (click to go there), tooltips with the boss notes. Mouse wheel zooms on the cursor (up to 4x), dragging pans. Opens from the codex (new Map button next to the dungeon name) or with `/codex carte` (the dungeon you are in, by the game's map then by instance ID). Escape closes it.
- **New** - `Modules/QOL/Forever/DungeonMapData.lua`, generated by `Tools/fdr_extract.js` and `Tools/gen_mapdata.py` from **ForeverDungeonRoutes by Checkov23 (MIT License)**: dungeon list, floors and art tiles from the game's map tables, boss positions, notes and floor links of its built-in routes, names in English, French, German, Spanish and Portuguese. Its licence text is in `DungeonMap.lua`.
- **Note** - The maps of the new Forever dungeons in ForeverDungeonRoutes are Santiago Reyes' (Atlas de Azeroth: Forever), used there with his permission and not under the MIT licence: they are not included. The codex Map button is greyed out for those dungeons and its tooltip says why.
- **Note** - The Russian, Spanish (Mexico) and Italian clients lack the game's tiles of these maps: there TMF uses the tiles of ForeverDungeonRoutes when that addon is installed, and shows a line saying so otherwise.

#### Quest dialogue (new)

- **New** - `Modules/QOL/Dialogue/Dialogue.lua` (`dialogue.*`): NPC conversations (`GOSSIP_SHOW`), greetings (`QUEST_GREETING`) and the quest pages (`QUEST_DETAIL`, `QUEST_PROGRESS`, `QUEST_COMPLETE`) open on one bronze and gold parchment panel: NPC name over a gold crest, quest title, divider, objectives, rewards, numbered choices (active quests, available quests in their difficulty colour, gossip options) and two key-cap buttons.
- **New** - Typewriter text: the text is revealed with the engine's alpha gradient (`FontString:SetAlphaGradient`, speed in the options); a click or Space shows it all at once. Every gradient call is protected, and the full text is shown by placing the gradient past the last character (the client refuses a length of 0).
- **New** - Keyboard, out of combat: Space / Enter continue, accept or turn in, 1 to 9 pick a choice (or a reward when turning in), Escape declines or leaves. The key is kept or passed on before the action runs, and Space is also bound to the main button while the panel is up (override binding, dropped when the panel hides and as a fight starts). Escape also works in combat (`UISpecialFrames`).
- **New** - Every action is the game's own function (`C_GossipInfo.Select*`, `AcceptQuest`, `CompleteQuest`, `GetQuestReward`, `CloseQuest`...). The game's `GossipFrame` and `QuestFrame` lose their events while the module is on and get them back when it is turned off; a page that fails to build hands that conversation to the game's window. Stands down when Immersion or DialogueUI is loaded. Gossip to quest: the panel stays (close delayed 0.12 s, cancelled by the next page), and the gossip close that follows the quest page no longer closes it.
- **New** - `DialogueRewards.lua`: reward cards in two columns, quality colour on name and slot, green arrow on usable gear with a higher item level than the worn piece (or an empty slot), purse on the choice with the best sell value, count. Hover shows the item, Shift compares, Ctrl dresses up, Shift-click links. Money, experience and a taught spell as small cards. On the progress page, the required items show carried / needed, counted by item ID (then by name), and all as carried when the game says the quest can be turned in.
- **New** - `DialogueScene.lua`: the camera zooms to `dialogue.cameraZoom` on the NPC; the interface fades (own tween on `UIParent`'s alpha) while the panel, item tooltips and popups stay visible; cinema bars slide in. The scene ends whenever no dialogue or book is on screen (checked every 0.3 s while a scene is on), the interface always comes back (even when a new dialogue starts half-way through the fade back), and a fight brings it back at once. The zoom goes back at the end.
- **New** - Optional side offset of the camera (`dialogue.cameraShift`, `test_cameraOverShoulder`) so the NPC stands beside the panel. Off by default: it is an experimental camera setting and the game asks to confirm it on Forever; above 0 the options say to pick Accept. The offset is given back at the end, or at the next login after a crash.
- **New** - `DialogueBook.lua`: `ITEM_TEXT_*` (books, letters, plaques) open a TMF book: parchment page tinted by material (stone, marble, silver, bronze), gold corners, title and divider, `SimpleHTML` body (plain and HTML texts), page number, arrows. Right / Space next, Left previous, Escape closes; pages slide in, the screen darkens behind (option). The game's `ItemTextFrame` loses those events while this is on.
- **New** - Textures drawn for TMF in `Assets/Textures/Dialogue/`: parchment and page, corner filigree, divider, crest, key cap, slot, button, highlight, upgrade arrow, shine band, cinema bar.
- **New** - Options: Adventure > Quest dialogue (position, size, text size, writing speed, detailed rewards, camera distance and offset, in dungeons, hide interface, cinema bars, books, darkened screen). Module registry entry.
- **New** - `/tmf dialogue`: state of the panel, keyboard and scene, and the last 30 events, keys and actions, to check the dialogue in game. Listed in `/tmf help`.
- Idea from DialogueUI by Peterodox (no licence, all rights reserved): nothing of its code or art is used.

#### Overlord Forever compatibility (new)

- **New** - `Modules/QOL/Chat/ChatOverlord.lua`: with the Overlord addon (Troma) loaded, TMF opens a chat tab named "Overlord" and every Overlord notification goes there (captures, general, kills, layer codes, faction calls). Without Overlord, nothing: no tab, no hook.
- **New** - The tab is a normal Blizzard chat window (`FCF_OpenNewWindow(name, true)`) with no message group and no channel, so only Overlord lines land in it. It is created once per character (`TomoModForeverCharDB.overlordTabCreated`), docked, and the tab the player was reading stays selected. Postponed after combat if needed.
- **New** - Routing wraps `Overlord:PrintNotification`, the one method Overlord uses for its player messages. Tab closed or option off: Overlord's own code runs unchanged (its notification tab setting included). `OverlordDB` is never written. Raid-warning banners, debug lines and the loading line stay where Overlord puts them.
- **New** - Option Skins > Chat > Overlord (`chatV4.overlordTab`, on by default), shown only when Overlord is loaded: turning it on brings a closed tab back, turning it off closes it. Six locales.
- **Changed** - `## OptionalDeps: Overlord` so Overlord loads first.

#### Resource glow (new)

- **New** - `Modules/QOL/Forever/ResourceGlow.lua` (`resourceGlow.*`): ore veins, herbs, chests and quest objects glow as you get close, in their colour (copper, green, blue, gold). Far: dim, slow pulse. Ready: bright, turning arcs, expanding ring, rising sparks. Locked (skill too low, locked chest): red. One object at a time, the one the game's soft targeting picks (`softinteract`); the glow follows its nameplate.
- **New** - What the object is: the cursor the game would show on it (`SetUnitCursorTexture`: mining pick, herb hand, lock, loot hand); quest objects by `C_QuestLog.UnitIsRelatedToActiveQuest` or a quest line in their tooltip; chests by a chest word in the name (six languages) or by an object ID already looted (learned from the loot window, `GetLootSourceInfo`). Kept per GUID until the target, the quest log or the loot changes. Only world objects: no NPC, no corpse. The fishing bobber is left to `Fishing.lua`.
- **New** - Options: Adventure > Glow (per object kind, only what the character can gather, nothing on locked objects, nothing in combat, range 5 to 15 yards, size, height, intensity). Animations follow the global level. Module registry entry.
- **New** - CVars while on: `SoftTargetInteract` 3, range, all-around arc, `SoftTargetInteractOnlyInRange` 0, `SoftTargetIconGameObject` 1, `nameplateGameObjectMaxDistance` at least 40. `SoftTargetNameplateInteract` is opened only for an object that should glow. The player's values are captured once (`resourceGlow.saved`), given back at logout (applied again at login) and when the option is turned off; nothing is written in combat.
- **New** - Stands down when the Lueur addon is loaded. Idea from Lueur (no licence, all rights reserved): nothing of its code or art is used, TMF textures only.

#### WoW: Forever look (new)

- **New** - `Core/ForeverChrome.lua` (`TomoMod_ForeverChrome`): the Forever look shared by the chat, the minimap, its info panel and the damage meter. Tiled dark leather, bronze moulding with filigree corners and a gold gem, a crest, 3-slice golden title plates, bronze button settings with a coloured glow for states, a glint that runs along the top moulding now and then, gem dividers, breathing unread gems. Follows the global animation level (glint with full animations only); `RefreshAnimations` is called when the level changes.
- **New** - `Assets/Textures/Forever/`: fill, vignette, edges, corner, crest, plate (left, middle, right), socket and its glow, gem, glint, tab glow, divider, meter bar. Drawn for TMF.
- **Changed** - Chat: leather on every surface, moulding and corners around the whole chat (level 99, between the surfaces and the buttons), gem divider under the tabs, tabs in leather with a bronze line, golden title and warm glow on the open tab, gold gem for unread tabs, sidebar buttons set in bronze (active, warning and danger as glows, pressed icon nudge). Every bluish fill and grey text of the chat moved to the warm palette.
- **Changed** - Minimap: new border choice "Forever (bronze and gold)", the default (a minimap on the old default "class" moves to it once; "class" and "black" stay). Moulding and corners around the map, tracking and addon collector buttons set in bronze, tracking panel and collector box in leather.
- **Changed** - Info panel (Forever border): zone name on a gold plate on the top moulding (golden title, soft fade in on zone change), clock on a plate on the bottom moulding; subzone, coordinates and durability moved clear of the plates. Plates follow the minimap size.
- **New** - Damage meter skin "Forever", the default (a meter on the old default "Tomo Dark" moves to it once, with its bar settings): leather window, moulding, corners and a crest above the window, gem divider under the header, golden accent, warm text colours, bevelled bar texture "Tomo Forever" (registered in LibSharedMedia). The combat timer moves clear of the corners. Every other skin is unchanged.
- **New** - Frame opacity, to draw less attention to the chat or the minimap: Skins > Chat > Frame opacity (`chatV4.appearance.frameAlpha`: moulding, corners, glint and gem divider; surfaces and text unchanged) and General > Minimap > Border opacity (`minimap.frameAlpha`: Forever moulding or the plain class / black border; the map unchanged). 0 to 100 %, 100 % by default.

#### Changed

- **Changed** - Settings migration `dialogueShiftOff`: the dialogue camera side offset is reset to 0 once.
- **Changed** - What's New and the six locales (`Locales/Locale_139.lua`) cover the quest dialogue, the scene, rewards, books, the Overlord tab, the resource glow, the Forever look and the fixes below.

#### Fixed

- **Fixed** - World map: `ADDON_ACTION_BLOCKED ... Button:SetPassThroughButtons()` on every map refresh (reported since 1.3.6). The map markers were a data provider in the map's own list, which tainted the pins the game's quest provider acquired. They now follow the map through hooks (`OnMapChanged`, `OnCanvasScaleChanged`, show and hide) and the map's providers are left alone.
- **Fixed** - Diagnostics: more normal game messages are no longer logged as UIError (report session 179): no pockets to empty, non-empty bags, ammo-only slots, line not in fishable water, while swimming, a more powerful spell already active, while moving (FR and EN).

## ####################################

## CHANGELOG 1.3.8

#### Group quest progress

- **Fixed** - Shared quest progress showed nothing in the first in-game test (3 players): messages sent at login or during a loading screen can be lost, and only changes were sent afterwards. Now, 5 s after each loading screen a hello and the full list go out again; a tooltip that finds a member on the quest with nothing from them asks again (at most every 15 s); a member still "Unknown" while loading no longer wipes what we had; if the client refuses the party channel the instance channel is tried (group finder groups), and the reverse. `/tmf groupe` prints what was sent, refused and received per member.
- **Changed** - `/tmf groupe` is listed in `/tmf help`, and its report is translated in the six languages (`Locales/Locale_138.lua`).
- **Fixed** - Second in-game test (3 players): each sent 37 messages, none refused, none received. Members we hear nothing from 10 s after a hello are now reached by whisper as well (`WHISPER` addon messages, name with realm when it differs), and someone who writes to us by whisper gets our messages that way too; the prefix is registered again after a loading screen if the client lost it, and `CHAT_MSG_ADDON_LOGGED` is listened to as well.
- **New** - `/tmf groupe` also shows the prefix registration result, every `TMFQ` event received before any check (own echoes, secret values, per channel) and who is on whisper, to tell a message that never arrives from one dropped on arrival.

## ####################################

## CHANGELOG 1.3.7 - Release

#### Livelier frames and bars

- **New** - Smooth bars (`unitFrames.smoothBars`): unit frame health and power bars glide to their new value with the engine's own easing (`StatusBar:SetValue` with `Enum.StatusBarInterpolation.ExponentialEaseOut`, C-side, secret-safe). A new unit in the frame (target swap) or a power type change snaps. Off with the option or with animations set to none.
- **New** - Heal gain (`unitFrames.healGain`): a green bar under the health fill is set at once to the new health; with the fill gliding, a heal shows its green part first and the fill flows into it, while on a hit it stays hidden under the fill. No comparison of values, so secret health is never read. Layers: trail (-2), gain (-1), fill; the lowest visible bar carries the background.
- **New** - Spent trail (`unitFrames.powerTrail`): a pale bar under the power fill drains 0.4 s after mana / energy is spent, like the health trail (shared `TrailTo`).
- **Changed** - Health and power bars sit 5 levels above their frame so the trail, heal gain and the Forever skins' plate / background (now -3 / -4 under the fill) each have a level of their own; the threat border moves to +7.
- **New** - `EdgeAlerts.lua` (`edgeAlerts.*`): a glow along the screen edges, four gradient textures under the interface, click-through. Red and breathing under the health threshold (30 %), blue under the mana threshold (20 %, mana users, in combat only by default). Health wins; nothing while dead. Breathing (AnimationGroup) with full animations, steady otherwise, never hidden. Readable values are compared; when the client keeps them secret, `UnitHealthPercent` / `UnitPowerPercent` with a colour curve light it engine-side. Options page with test buttons, thresholds, depth and intensity.
- **New** - Quest tracker (`objectiveTracker.animateProgress`): the progress bar under a quest glides to its new value (same quest only); an objective whose text changed since the last draw gets a gold glint behind its line (texts remembered per quest, forgotten on turn-in or abandon).
- **New** - Quest tracker (`objectiveTracker.zoneBanner`): on a zone change the new zone's name rises above the tracker with a gold underline, then fades (2.5 s). Not at login, not while the tracker is hidden, not with animations off.
- **Fixed** - Quest tracker tooltip: in a group, the members on the same quest are listed again (class colour, check or cross, `C_QuestLog.IsUnitOnQuest`), as with the game's own tracker. Party only, not in a raid.
- **New** - `Quest/PartyQuests.lua` (`objectiveTracker.shareProgress`): group members running TMF share their quest progress over addon messages (prefix `TMFQ`, party channel or instance channel, party only, never in a raid). A full list when you join, when someone new joins or in answer to a hello; then only the quests that changed, at most every 1.5 s, never in combat (held until it ends; no combat log read); messages under 255 bytes. The tracker tooltip's group lines show it: "Ready to turn in", "Failed", or the counts per objective (with the objective's name when there are several); members without TMF keep the check / cross. Data of members who left is dropped. The tracker's quest log reader is shared (`OT.GatherLog`).
- **Fixed** - Waypoint: tracking a quest sometimes showed no beacon until a reload. The beacon followed a cached navigation frame after the game destroyed and rebuilt it; it now asks the game every time and re-anchors when the frame changes (and makes the new one transparent, not the old). And a beacon kept off because you stood in the quest area, or outside the waypoint's zone with "zone only", stayed off after you left, since no event tells that: while something is tracked and the beacon is off, the state is checked again every second.
- **New** - Bags (`bags.slots.newGlint`): items the game flags as new (`C_NewItems.IsNewItem`) get a golden light sweeping over the icon every few seconds (clipped band, AnimationGroup; a soft gold veil with reduced or no animations). Built on the first new item a slot shows, nothing on Blizzard's secure button. Closing the bags clears the flags (`C_NewItems.ClearAll`), as Blizzard's bags do.
- **New** - Options window: the hero and the cards of a page rise into place one after another (8 at most, 45 ms apart) when a page opens, not on an in-place refresh; navigation rows and section titles get a hover wash that fades in and out (`K.HoverFade`), the current page's accent bar grows from the middle, the "Show me" button glows softly. All follow the window's animation setting and the global level.
- **New** - XP bar (`xpEdge.glide`, `xpEdge.restedShimmer`): after a gain on the same level the earned part lights at once in pale gold and the fill flows into it (eased in the bar's existing OnUpdate, only while it moves); level changes and losses snap. A light passes over the rested part every few seconds (clipped frame, Translation in an AnimationGroup, full animations only).

## ####################################

## CHANGELOG 1.3.6 - Release

#### Forever frame style: official skin

- **New** - `Units/ForeverArt.lua`: the Forever look (`unitFrames.style = "forever"`) gets an official skin, on by default (`unitFrames.foreverArt`; `false` = the classic flat strip of `ForeverStyle.lua`, unchanged). The frame is drawn with WoW Forever's own unit frame art read from the game (atlas `UI-HUD-UnitFrame-Target-PortraitOn`, nothing copied into TMF): the atlas is cut in three slices across its full height, the left end (x 0-8) and the right part (x 120-194: plate end, ring and rim) keep their size and the middle stretches with the width, so the ring stays whole without a mask. Tinted bronze, mirrored for the frames whose ring is on the left (player, pet, target of target). Health and power sit in the plate's slots (the health bar runs down to the power slot's bottom when the power bar is off), the name in the name box over the game's reaction tint (`...-PortraitOn-Type`, class colour for players), a 2D portrait under the ring, the level on the game's small disc.
- **New** - State art on the ring: the elite / rare / boss dragon from the game's own `GetBossPortraitFrameData`, the skull on the level disc for a "??" target or focus, the quest mark for a quest boss or a hostile unit tied to an active quest (`UnitIsQuestBoss`, `C_QuestLog.UnitIsRelatedToActiveQuest`), the PvP crest (faction or free-for-all), the engine's raid marker and leader crown moved onto the ring, and on the player frame the combat swords, the resting corner piece and a lit copy of the plate pulsing in the threat colour, red in combat or gold while resting (steady glow at the reduced or none animation level). Refreshed on combat, resting, threat, classification, faction, quest log, portrait and level events. Secret values hide the art.
- **New** - The click area reaches over the ring (`SetHitRectInsets`, out of combat), so a click on the portrait targets like on Blizzard's frames.
- **New** - Frames > Shared style: Forever skin (official or classic). Official skin sizes per frame: width (stretches the middle of the plate) and scale (100 % = Blizzard's art; player and target 130 %, focus 100 %, pet 75 %, target of target 65 %). The classic skin keeps its own sizes and its portrait option.
- Credit: the geometry, the slicing idea, Blizzard's placement table and the state art follow FlareUI by Malkkav (MIT License, https://github.com/malkkav/FlareUI), rewritten for TMF's unit frame engine. No FlareUI file is shipped.

#### Options window

- **Changed** - The Frames > Animation HUD page is only listed (sidebar and search) while the Animation look is the chosen frame style. Pages can now declare `visible = function() ... end` and a `fallback` page: a saved last page or a link to a hidden page opens the fallback instead, and the sidebar is laid out again whenever a page is rebuilt (choosing a style shows or hides the page at once).

#### Level up, notifications, quests in tooltips, animation level

- **New** - Interface animations (home page of the options): full, reduced or none, stored in `animations.level` and read through `TomoMod_Utils.AnimLevel()` / `AnimFull()` / `AnimAny()`. Full: everything. Reduced: short fades and feedback only, no movement, scale, shake, looping pulse, sweep or flying icon. None: frames appear and disappear at once. Followed by the quest tracker (fade-in, completion flash), the bag space banner (pop, count-up, shake, pulse, fade), the class trainer reminder (fade, glint), the new spell ranks (flying icon), the camp flames, the XP bar (sweep, badge flash), `U.Pop` / `U.Shake` (every caller), the options window (`K.Animated`), and the new modules below.
- **New** - Level-up celebration (`Toasts.lua`, `levelUp.*`): a golden ring opens in the middle of the screen with a turning dashed ring, a glow, embers flying out, "Level N" popping and a gold line drawing under it. At even levels it says how many spells wait at the class trainer (`TomoMod_TrainerReminder.PendingFor(level)`, new: the level comes from `PLAYER_LEVEL_UP` before `UnitLevel` catches up). While it is on, the XP bar keeps its sweep and badge flash and leaves the big title to it (`TomoMod_Toasts.OwnsLevelUp()`).
- **New** - While the celebration plays, the game's own level-up banner is hidden (`levelUp.hideBlizzard`, on by default): `LevelUpDisplay` and/or `EventToastManagerFrame`, whichever the client has, only for 4 s after `PLAYER_LEVEL_UP` so other toasts stay; nothing is unregistered.
- **New** - Notifications (`Toasts.lua`, `toasts.*`): bronze banners stacked under a movable anchor at the top of the screen, newest on top, for quests turned in (`QUEST_TURNED_IN`, with XP and money), quests becoming complete (only known quests with objectives going from unfinished to finished: nothing at login, nothing for a "talk to" quest complete on accept), loot of a chosen quality (rare by default), new reputation standings (not every gain), areas discovered and spells learned (gathered for 1.2 s, so a "Train all" gives one banner). The messages are read from the game's own strings (`LOOT_ITEM_SELF*`, `FACTION_STANDING_CHANGED`, `ERR_ZONE_EXPLORED*`, `ERR_LEARN_*_S`) turned into patterns, numbered placeholders (`%2$s`) included, so every client language works. Up to `maxShown` at once; when more come, the oldest gives its place once it has been on screen 1.5 s. Hover pauses the timer; click a quest banner to open the log, right click to close; loot and spell banners show their tooltip.
- **New** - Quests in tooltips (`QuestTooltip.lua`, `questTooltip.*`): hovering a monster or an item a quest of your log asks for adds the quest title and the objective line. Each objective is cut back to the name it counts with `QUEST_MONSTERS_KILLED`, `QUEST_ITEMS_NEEDED`, `QUEST_OBJECTS_FOUND` as patterns, and the tooltip name must equal it (case aside): no false match on "Wolf" for "Forest Wolf". Every quest of the log counts, watched or not. Index rebuilt on `QUEST_LOG_UPDATE` (coalesced 0.5 s), lines added through `TooltipDataProcessor` post-calls, secret names skipped. Stands down when Questie shows its own quest tooltips (`TomoMod_Compat.QuestieOwnsTooltips()`, Questie's `enableTooltips`).
- **New** - Options: Adventure > Notifications (level up and notifications, with tests) and Adventure > Quests in tooltips. Both new modules are in the module registry (notifications anchor movable with the others).

#### Mana bar, gathering, quest rewards, fishing, world map

- **New** - `ManaBar.lua` (`manaBar.*`): on the TMF player frame power bar, while it shows mana. A spark runs along the bar for the five seconds without regeneration after a spell (`UNIT_SPELLCAST_SUCCEEDED` with mana spent), then a lighter spark marks each 2 s regeneration tick while mana moves. While casting or channelling, an overlay at the end of the fill shows the mana the spell will cost (`C_Spell.GetSpellPowerCost`, secret-safe: the value is handed to a StatusBar, never compared). Test button in the options.
- **New** - `GatherTips.lua` (`gatherTips.*`): herb and ore tooltips (English and French node names) show the Classic skill required, coloured like recipes against your Herbalism / Mining (orange: below, yellow, green, grey); skinnable beasts (`UNIT_SKINNABLE_LEATHER`) show the Skinning required by their level.
- **New** - `QuestReward.lua` (`questReward.enabled`): in the quest frame and the map's quest details, a purse marks the choice reward with the highest vendor price (count included); refreshed when item data arrives.
- **New** - `Fishing.lua` (`fishing.*`) and `Bindings.xml`: a Fishing key (Key Bindings > AddOns > TomoMod Forever), a secure macro button whose text is written out of combat before each press: equip a pole from the bags, else apply the best lure from the bags when the main hand has no temporary enchant (option), else cast Fishing. The button is registered for both click edges: the modern client only acts on the edge `ActionButtonUseKeyDown` picks. Reel In (option): during the fishing channel the same key is overridden to `INTERACTTARGET`, with soft interact on and reaching the bobber (`SoftTargetInteract` 3, `SoftTargetInteractArc` 2, `SoftTargetInteractRange` 60, hand icon on the bobber `SoftTargetIconGameObject` / `SoftTargetIconInteract`; previous values given back with the sounds, or at the next login after a crash), the override removed when the channel stops. Double right click on the world casts (option, pole in hand): a short right click on the world arms the next one for 0.4 s (global mouse events: the world frame does not receive right clicks); line out, that click reels in. Fishing sounds (option): effects up, music and ambience muted while fishing, restored 20 s after the last cast, at logout, or after a crash at the next login.
- **New** - `MapMarkers.lua` (`mapMarkers.*`): a world map data provider with its own pins: flight points of the zone (`C_TaxiMap.GetTaxiNodesForMap`, your faction and neutral), dungeon entrances from the codex (your `/codex set` corrections included; on zone and continent maps, wings sharing a door merged), boats and zeppelins (Classic positions). Hover names the marker, click sets a waypoint (TMF arrow when on). Comfort: fade the map while moving (game `mapFade` CVar, previous value given back) and see the game behind the maximized map (backdrop opacity, optional click-through).
- **Fixed** - Quest tracker: after turning in or accepting a quest, Blizzard's objective tracker showed again over TMF's. The game puts its tracker back in the screen's managed-frame container (`SetParent`) when that layout is rebuilt; a `SetParent` / `OnShow` hook now sends it back to the hidden parent on the next frame (out of combat, else after it), and it stays transparent while hidden.
- **Fixed** - Nameplates: a soft-targeted world object (fishing bobber, chest, node) got a health bar reading "Offline". World objects (`UnitIsGameObject`, else a non-player that is not "connected") now get a name-only plate, whatever the friendly name-only setting.
- **New** - Options: Adventure > Mana bar, Gathering and rewards, Fishing, World map. All five modules are in the module registry.
- Note: ideas taken from the feature list of EUI Standalone Forever Essentials (all rights reserved). Nothing of its code is used: everything is written for TMF.

#### Code audit after 1.3.5 (errors, memory, CPU)

Whole addon checked: 247 loaded files, `luacheck` (Lua 5.1, plus undefined-global reads), every `OnUpdate`, ticker and high-frequency event, every growing table, static data measured in Lua 5.1. No syntax error, no leaked global, no unthrottled per-frame work, frequent unit events all filtered (`RegisterUnitEvent`), histories all capped, no forced `collectgarbage`.

- **Improved** - `TrainerData.lua` drops the eight classes you are not at load: 360 KB of tables down to 47 KB. Only `TrainerReminder` reads it, for your own class.
- **Improved** - Diagnostics: stack (4000 chars) and locals (2000 chars) are capped at capture. `debuglocals` dumps whole tables, and entries are kept in SavedVariables (up to 500).
- **Improved** - Diagnostics: the report gains a `Memory:` line (TMF's own memory, measured when the report is built).
- **Fixed** - Diagnostics: normal game messages from report session 151 are no longer logged as UIError: shapeshift form, "Must be in Bear Form", "Can't use that here", item not usable, no equipment slot, camp placement and full camp (FR and EN keywords).
- **Fixed** - Diagnostics: seven em dashes saved as double-encoded UTF-8 showed as garbled text in the report and console.

## ####################################

## CHANGELOG 1.3.5

#### Quest tracker: rebuilt from scratch

Player reports: quests in no particular order, colours that mean nothing, the Ready to turn in group mixed with everything else, quests missing from the tracker. The cause was structural: up to 1.3.4 `ObjectiveTracker.lua` re-skinned Blizzard's Retail objective tracker, walked its frame tree and sorted blocks by Retail quest classification (campaign, world quest, legendary, calling...), none of which exists on Forever. Every quest fell in the same bucket in log order, and the re-parenting fought Blizzard's own layout (combat flicker, blocks shown then hidden, 1.2.7 / 1.2.8 / 1.2.9 fixes).

- **Changed** - TMF now draws its own tracker straight from the quest log (`C_QuestLog.GetInfo` / `GetQuestObjectives`, Classic `GetQuestLogTitle` / `GetQuestLogLeaderBoard` as fallback). Blizzard's tracker (`ObjectiveTrackerFrame`, `QuestWatchFrame`) is moved under a hidden parent out of combat, and put back when the module is switched off. `TomoMod_ObjectiveTracker` keeps its public API.
- **New** - Sections: Pinned, Ready to turn in, then one per zone (quest log headers). The zone you are in comes first and is marked; the others fold by themselves (option), and the folds you make last until you change zone. Each zone header shows its level range and quest count.
- **New** - Sort inside a section: by level (default), name (A-Z, `strcmputf8i` so accents sort right), progress, or distance when `C_QuestLog.GetDistanceSqToQuest` exists. Zone order: current zone then by level, by name, or quest log order.
- **New** - Colours with a meaning only: the level takes the quest difficulty colour (`GetQuestDifficultyColor`), titles stay off-white (option to colour them too), finished objectives turn green, failed quests red. Optional tag (Elite, Dungeon, Group N) and a thin progress bar per quest.
- **New** - The tracker follows the check boxes of the quest log (`C_QuestLog.GetQuestWatchType`, refreshed on `QUEST_WATCH_LIST_CHANGED`): untick a quest in the log and it leaves the tracker, tick it and it comes back. "Hide from the tracker" unticks it in the log too. A pin only moves a ticked quest to the top. "Every quest, ignoring the quest log boxes" stays available as an option, with its own hidden list (migration `questTrackerWatched` sets every profile back to the check boxes).
- **New** - Clicks: open the quest (click again closes the log), Shift link in chat, Ctrl pin to the top. Right click: open, pin, arrow (`C_SuperTrack`, when available), link, share with the group, hide, abandon (Blizzard's confirmation). Header: left click folds everything, right click (or the three dots) opens the quick menu for display, sort and zone options.
- **New** - Quest item buttons (`SecureActionButtonTemplate`, `type = item`) beside each quest, left or right of the tracker, with cooldown, charges and an out-of-range tint.
- **New** - A green pulse when a quest becomes ready to turn in, a short fade-in for a newly accepted quest.
- **New** - Mouse wheel scrolls when the list is taller than the screen (or the max height option); a footer says how many quests are below.
- **New** - Opacity in combat, width, max height, item side, tooltips, level, tags and progress bar in Skins > Quest tracker.
- **Changed** - Combat: item buttons are parented to the header, so the header is never moved, resized, shown or hidden in combat (alpha only). While an item button is on screen a change of structure waits for `PLAYER_REGEN_ENABLED` and only the texts are refreshed in place; without one the tracker re-lays out freely.
- **Fixed** - The title bar is clamped to the screen: the tracker can no longer be lost off screen (`/tmf tracker reset` stays available).
- **Changed** - Pins, hidden quests and folded sections are saved per character (`TomoModForeverCharDB.questTracker`).
- **Changed** - Migration `questTrackerV2`: the bucket keys (`buckets`, `bucketsCollapsed`, `zonesCollapsed`, `minimized`) are dropped. A saved position anchored by its top is kept; any other goes back to the default corner (it was measured on Blizzard's frame, up to 4000 px high).
- Questie: unchanged, TMF stands down when Questie draws the tracker.

#### Class trainer reminder

- **Fixed** - The reminder showed on every level up as soon as a spell was waiting, so a spell left unlearned at 52 brought it back at 53. `Remind` now returns at odd levels, on level up and at login alike (54 yes, 53 no). The move-mode preview is unchanged.

## ####################################

## CHANGELOG 1.3.4

#### Quest tracker: reset position

- **New** - `TomoMod_ObjectiveTracker.ResetPosition()`: back to the default place (`TomoMod_Defaults.objectiveTracker.position`, top right) and a 100 % scale, applied live. In combat the settings are written at once and the move waits for `PLAYER_REGEN_ENABLED`. Reported: a player changed something in Blizzard's Edit Mode and his quest tracker vanished since, off screen. The tracker is not clamped to the screen (on purpose, see `ApplyPosition`) and its place is TMF's own, re-applied on every load, so Edit Mode's reset cannot bring it back; the move-mode handle sits on the tracker, off screen with it. The only way back was a `/run`, and the code comment pointing to a "Reset position" setting referred to a button that did not exist.
- **New** - `/tmf tracker reset` (also `/tmf suivi reset`), listed in `/tmf help`.
- **New** - Skins (Apparence) > Obj. Tracker tab: "Reset the tracker position" button, with a line explaining when to use it.

#### Resource bars: druid combo points

- **Fixed** - Druid combo points only showed for spec 2 (Feral) in `CLASS_RESOURCES`. On Forever a low-level druid has no spec (`GetSpecialization` 0) or another one, so Cat Form showed no points with either unit frame look (TMF, Forever). They now follow Cat Form whatever the spec (`DruidResources`: `GetShapeshiftFormID() == 1`, energy power type as fallback), and `UPDATE_SHAPESHIFT_FORM` rebuilds the display when the druid enters or leaves Cat Form. The druid mana bar is unchanged.

#### Damage meter: death recap

- **Fixed** - The automatic death recap ("Show on death") never appeared when the player died mid-pull, the usual case. The recap ID was read from a `C_Timer` callback 0.5 s after `PLAYER_DEAD`, where the Deaths session comes back secret during combat. `PLAYER_DEAD` now only arms a 15 s window and the lookup runs synchronously in the next readable event (`DAMAGE_METER_COMBAT_SESSION_UPDATED`, `DAMAGE_METER_CURRENT_SESSION_UPDATED` or `PLAYER_REGEN_ENABLED`). The timer read is kept as an out-of-combat fallback.
- **Fixed** - A recap already shown is never opened again: the Overall session still holds earlier deaths.

#### Damage meter: stability

- **New** - `ns.SafeRegisterEvent(frame, event)`: event registration through `pcall`. An event unknown to the client used to throw and abort the whole calling file, taking the database and the windows down with it. Benchmark and Fight history already looked for this helper and fell back to a bare `pcall` because it was never defined. Used for the `DAMAGE_METER_*` events and the death recap.
- **New** - `ns.GetSessionFromType(sessionType, meterType)` and `ns.ResetAllSessions()`: protected wrappers around `C_DamageMeter.GetCombatSessionFromType` and `C_DamageMeter.ResetAllCombatSessions`. An error raised by the API (expired session, API change) no longer aborts the whole refresh handler. Used by the meter windows, the report snapshot, the spell and target breakdowns, the death recap lookup, the reset button, `/tdm reset` and the auto-reset on entering an instance.
- **Fixed** - Spell breakdown (player list) and Target breakdown (enemy list): the `combatSources` list is checked with `issecretvalue` before its length is read, which raised an error when the list came back secret.

#### Damage meter: Benchmark and Fight history

- **Changed** - Benchmark: the player DPS is no longer read on every `DAMAGE_METER_*` event while the benchmark is idle. The mode (armed, waiting for data, running, capturing) is checked before any session scan.
- **Fixed** - Benchmark and Fight history windows: Escape now closes them through `TomoMod_Utils.CloseOnEscape` instead of adding them to `UISpecialFrames`. Reassigning that global tainted it.

## ####################################

## CHANGELOG 1.3.3

#### Unit frames: "Animation" look, buffs and debuffs

- **Fixed** - Still no buffs or debuffs around the halo in 1.3.2: `/tmf anim debug` showed the aura engine available but 0 blocks built, with no error. The containers were built the Braise way (`CreateFrame("AuraContainer", ..., "CustomAuraContainerTemplate")` and our own button initializer), and on Forever that path failed quietly.
- **Changed** - The four aura blocks (player buffs and debuffs on the left, target buffs and debuffs on the right) now go through `TomoMod_AuraContainer.Create` / `.SetUnit` / `.ResizePending`, the builder already used by the TMF unit frames, nameplates and group frames on the same client. Same places, sizes, rows and options as before; still nothing read from addon code in combat.
- **Changed** - Look of the aura icons: dark backdrop behind each icon, dispel-coloured border on debuffs (was a dispel-coloured glow), remaining time inside the bottom of the icon, tooltip on hover. The small "pop" when a new aura appears is gone with the old buttons.
- **Changed** - Larger aura icons (buffs 26 instead of 20, debuffs 30 instead of 28) with more room between them (5 instead of 2): on the first render the remaining time ("47 m") was wider than a small icon and spilled over its neighbours.
- **Changed** - `/tmf anim debug` also says whether the TMF aura builder is there, the icon size of each block, and names the block that failed when one cannot be built (`AC.Create nil`).
- **Fixed** - `/tmf anim debug` raised an error on the container size, which the engine can make secret since it sizes the container from aura data. The size and button count are only printed when Lua may read them (`?x?` otherwise).

#### Unit frames: "Animation" look, target level

- **New** - Target level before its name above the halo, in the difficulty colour, with "Elite" / "Rare" when it applies, and "??" in red for bosses and skull-level targets. Refreshed on `UNIT_LEVEL` / `UNIT_CLASSIFICATION_CHANGED`, uses the effective level when the client has it, and falls back to the bare name if anything goes wrong.

#### Unit frames: "Animation" look, settings in Shared style

- **New** - Frames > Shared style, with the Animation look chosen: an "Animation look" card like the Forever sizes one, with theme, HUD size, text size, aura size, idle opacity, ember amount and values, plus "Move the elements" and "All HUD settings" (opens Frames > Animation HUD). The Animation HUD page shows the same controls in its "Look" card; both pages share one builder (`AnimLookControls`).
- **New** - Text size (`unitFrames.animation.textScale`, 0.6 to 1.8): every text of the HUD (names, values, timer, spell names), relative to the HUD size, applied live on refresh (`B.ApplyTextScale`).
- **New** - Aura size (`unitFrames.animation.auraScale`, 0.5 to 2.0): the buff and debuff icons and their place holders, relative to the HUD size, resized live through `TomoMod_AuraContainer.Relayout`, no `/reload`.
- **Changed** - The "Size" slider of the Animation HUD page is now called "HUD size", and "Ember amount" moved from the Centre animation card to the Look card.

#### Unit frames: "Animation" look, clicks

- **Changed** - Only the health arcs are clickable now (player, target and pet), plus the target's name and the target-of-target line. The power arcs (right side) no longer carry click zones: a left or right click on a resource used to target the unit or open its menu, it now goes through to the world.

#### Bags

- **Fixed** - Opening the personal bank raised `[ADDON_ACTION_FORBIDDEN] TomoModForever: PurchaseBankTab()`. On show, Blizzard's bank opens the bags and then, in the same call path, buys the free first bank tab, a protected action that fails as soon as that path is tainted. The Bags module replaced `BackpackTokenFrame.GetMaxTokensWatched` with an addon function (to keep three tracked currencies in combined mode), which tainted every caller; the override is removed and Blizzard's own value is used.
- **Changed** - The `combinedBags` CVar is only written when its value actually changes (`SetCVarIfChanged`), instead of on every login: a CVar written by an addon is tainted for the rest of the session and Blizzard's bag code reads this one while the bank opens.
- **Fixed** - The "Bags" switch of the Home page always read as on and did nothing: it pointed to the `bagsV4` manifest, which only owns the window position (passive, always on). It now drives the `bagSkin` module, like the Bags tab of the Skins page.
- **Fixed** - Moving a quest item left its gold quest border on the slot it came from, until another item filled that slot. The empty-slot path of `Slots:Render` reset every mark but the quest border and the quest-starter "!"; both are now hidden there. The native `IconQuestTexture` of the Blizzard item button is also made transparent, like its other decorative regions.
- **Fixed** - An item asked for by a quest objective lost its gold quest border, and went back on the throw-away list, as soon as the objective was complete ("Côtes de sanglier des rochers : 6/6"): `Triage.lua` only read unfinished objectives. Finished item objectives now count too, as long as the quest is in the log, since the items still have to be handed in; an unfinished objective wins when two quests ask for the same item.
- **Changed** - Item names are compared with accented capitals folded as well (`É` = `é`, Latin-1 range), on top of the apostrophes, no-break spaces and ASCII case already folded.

## ####################################

## CHANGELOG 1.3.2

#### Dungeon codex: new look

- **Changed** - The codex and its loot window are redrawn. Only the drawing code of `Modules/QOL/Forever/DungeonCodex.lua` changed: the data, the lists and filters, the quest states, the waypoints, the `/codex` commands, the tooltips and the clicks are untouched. A "Visual toolkit" section holds what both windows share (`Shell`, `TabStrip`, `RowLook`, `Flat`, `ScrollMark`): soft drop shadow, bronze edge with gold corners, title bar in a gradient with the player's level on a gold plate, and text with a soft shadow instead of an outline.
- **Changed** - Larger windows: the codex is 680 x 470 (was 600 x 420), the loot window 460 x 540 (was 440 x 500), and both are drawn 20% larger, text included (`ZOOM = 1.2`). The "Window size" option multiplies that, so 1.00 is the new size.
- **Changed** - "My level / All / Elites" and "Route / Quests" are text tabs sharing a gold underline that slides to the active one. "Loot (n)", which opens its own window, is a button at the right end of the same line. The header (name, levels and zone, tags) has a fixed height, so the tabs no longer move from one dungeon to the next; elite zones get a heading where the tabs would be.
- **Changed** - Dungeon list: the level range sits on a plate tinted like its status (in reach, soon, out of reach), the selected line has a gold wash and a bright bar on its left, and new dungeons are marked with a gold diamond instead of `*`.
- **Changed** - Route: each step is numbered in a gold diamond, the note is aligned with the steps, the position line has a pin, and "Set waypoint" is a gold button, as the main action.
- **New** - The quest list shows a scroll mark when there are more quests than fit (nothing said so before), and 7 lines are visible instead of 6.
- **Fixed** - The arrow of the routes ("Menethil → Theramore") was an empty box: Poppins has no such glyph. It is replaced when displayed by a drawn arrow (`Pretty`); the data file is unchanged.
- **Changed** - Loot window: boss headings on a gold band with their item count, item icons framed in the colour of their quality, every other item barely lighter, a slimmer scroll bar with drawn chevrons (same behaviour: hold the arrows, click the track, drag the thumb, wheel), and "For me: on / off" is now a switch.
- **New** - Animations, driven by one hidden frame that sleeps when nothing moves: the window fades in and the gold rule under its title opens from the centre, the lines of a list arrive one after the other, the tab underline slides, hovers fade in and out, the detail fades in on another dungeon or tab (not on the refreshes that quest and item events trigger), and the "For me" switch slides.
- **New** - `Assets/Textures/Codex/`: 12 textures (shadow, corner, gradients, diamonds, chevrons, arrow, pin, cross), white shapes tinted with `SetVertexColor`, generated by `Tools/gen_codex_textures.py`. New texture files need a full restart of the game, not a `/reload`.
- **Changed** - The lines of the quest list are built by `QuestRow`, split out of `CreateWindow`, which would otherwise pass Lua's limit of 60 upvalues per function. Their tooltip and click code is copied as it was.

#### Unit frames: "Animation" look

- **New** - `Modules/Interface/AnimHUD/`: a third look for the unit frames, `unitFrames.style = "animation"`, chosen in Frames > Shared style next to TMF and Forever. It is the halo of Braise 1.11 (TomoAniki's HUD addon) brought into TMF, settings in `unitFrames.animation`: thin arcs around the character instead of boxes. Your health (left) and power (right), the target one ring further out (class or reaction colour, name above the halo, slides in on target change, no power arc for creatures without one), the pet one ring further in (opens on summon), the target of target above the target's name ("YOU" in the combat colour when the target turns on you). Health arc colour from a C-side curve, low-health red glow on it, values by the arcs. Idle, the halo dims to the chosen opacity and breathes; it wakes up on a target or missing health.
- **New** - Signs: cast arcs (`UnitCastingDuration` / `UnitChannelDuration` timers, so secret cast times are fine; flash on success, red "Interrupted"), threat gauge at the top (in a group or with a pet, tank mode), combo points as pips under the character (read like ResourceBars since 1.3.1: `GetComboPoints` on the target when `UnitPower` reads 0, cap 5 when `UnitPowerMax` reads 0, refreshed on target change), buffs / debuffs of the player (left) and target (right) through the client's `AuraContainer`.
- **New** - Centre animation: two rings turning in opposite directions (slow idle, fast in combat), embers (theme colours, class motion optional), and on combat start a shockwave, two blades, arcs snapping in with a flash and the rings popping; on combat end a closing wave. Combat timer under the halo. Four themes: Ember, Frost, Sap, Class.
- **Not ported** (on purpose): Braise's screen-edge heat and low-health vignette, level-up fanfare, after-combat recap card with the XP gained, and its missing-buff reminders (TMF has its own).
- **New** - With this look, the TMF frames of the player, target, target of target and pet are switched off the oUF way (`UF.ApplyAnimationVisibility`: `Disable`, flagged `_animHidden` so `ToggleLock` and the master switch leave them off) and come back when the look changes, no `/reload`. The pet and target-of-target frames can be kept (`keepPetFrame`, for the hunter pet mood; `keepToTFrame`). Focus and boss frames keep the TMF look.
- **New** - The TMF cast bars of the player, target and pet are not built with this look (`CB.CreateCastbar` asks `TomoMod_AnimHUD.HidesCastbar`), nor the GCD spark; they are rebuilt when the look changes. Blizzard's cast bars are kept hidden.
- **New** - Clickable arcs: chains of small `SecureUnitButtonTemplate` buttons along each arc (left-click targets, right-click opens the unit menu, hover shows the tooltip); the target, pet and target-of-target zones follow `RegisterUnitWatch`. Changes made in combat wait for the end of the fight, as does switching the look.
- **New** - Move mode: one handle per element plus one for the whole HUD, right-click a handle to put it back (`unitFrames.animation.offsets`). From the options page, `/tmf anim`, or with the layout mode (`/tmf layout`). `/tmf anim test` plays a demo fight.
- **New** - Options: Frames > Animation HUD (theme, size, idle opacity, values; target, pet, target of target, clicks, keep the TMF pet / ToT frames; cast arcs, threat, tank mode, combo points, auras; rings, embers, amount, class motion, shockwave and blades, timer; reset). Frames > Shared style explains the look.
- **Changed** - If the Braise addon itself is loaded, the Animation look stands down (two halos would overlap) and the options page says so.
- Textures in `Assets/Textures/Animation/` (from Braise), font Poppins already shipped by TMF.
- **Fixed** - First in-game test: no buffs or debuffs around the halo. The aura blocks were given their unit once, at build time, under a parent that was still hidden. They now follow the TMF pattern (`TomoMod_AuraContainer.SetUnit`): unit, `SetEnabled(true)`, `UpdateAllAuras`, again on every refresh, target change and entering the world; the HUD anchor is shown before the build.
- **New** - `/tmf anim debug`: state of the look (style, Braise, active), last module error, and per aura block: option, host and container shown / visible, container size, unit accepted, button count.

## ####################################

## CHANGELOG 1.3.1

#### Resource bars: class power without a specialization

- **Fixed** - Rogues had no combo points in the resource bars (player report). On Forever the client often reports no specialization (low level), and `CLASS_RESOURCES` was looked up by spec index only, so nothing was built. The spec is now read with `C_SpecializationInfo.GetSpecialization` (global `GetSpecialization` fallback), and classes whose class power is the same in every spec get a `default` entry used when no spec is reported: Rogue (combo points), Paladin (Holy Power), Warlock (Soul Shards), Death Knight (runes), Evoker (Essence). Spec-specific powers (Chi, Arcane Charges, Icicles, Soul Fragments, Maelstrom Weapon, Tip of the Spear, Feral combo points) still need a spec.
- **Fixed** - Combo points read as 0 on Forever, where they are held on the target. `ReadPointPower` falls back to `GetComboPoints("player", "target")` when `UnitPower` reports 0, and to a cap of 5 when `UnitPowerMax` reports 0 (it was forced to 1, which drew a single point). Used by the segment, bar and band displays.
- **Fixed** - Changing target now refreshes the class power (combo points follow the target); it only refreshed the bar's alpha before.

#### Resource bars: missing resources

- **New** - A point-based class power whose cap is 0 for the character (a resource Forever does not have) is no longer drawn as one empty point: it is hidden. `UNIT_MAXPOWER` rebuilds the display if the resource appears later.

## ####################################

## CHANGELOG 1.3.0

#### Unit frames: shaman totems

- **Fixed** - Shamans did not see their totems with TomoMod's unit frames (player report). Blizzard's `TotemFrame` is a child of `PlayerFrame` (`PlayerBottomManagedFrameTemplate`, laid out by the player frame's bottom container) and disappeared when oUF hid the Blizzard player frame; moving it out is fragile, the container re-anchors it on every layout.
- **New** - `Modules/Interface/UnitFrames/Units/TotemBar.lua`: TomoMod's own totem bar, shamans only and only while TomoMod's player frame is on. One fixed spot per element in Blizzard's shaman order (`SHAMAN_TOTEM_PRIORITIES`: earth, fire, water, air), icon, reverse cooldown sweep and time left (`GetTotemInfo`, `GetTotemTimeLeft`, secret values skipped), `GameTooltip:SetTotem` on hover. Right click dismisses the totem: `DestroyTotem` is protected, so each spot is a `SecureActionButtonTemplate` (`type2 = "destroytotem"`, `totem-slot`); an empty spot goes transparent rather than hidden (secure frames cannot be hidden in combat). Under the player frame by default, movable with `/tmf move` (position kept in `unitFrames.totems.position`). Frames > Player, shamans only: show, icon size, spacing, empty spots, back under the player frame.

#### Adventure: missing buffs

- **Fixed** - Druids always had an "Omen of Clarity" icon among the missing buffs. On Forever Omen of Clarity is a passive spell: it leaves no aura on the player, so the check could never be satisfied. The `druid_omen` rule is removed from `Modules/QOL/Forever/MissingBuffs.lua`; Mark of the Wild / Gift of the Wild is still checked.
- **Fixed** - A buff refreshed in combat still showed as missing once out of combat (player report). An aura cast or refreshed in combat can keep a secret name after combat ends, and the scan skipped secret names, so the buff looked absent. The scan now falls back to the aura's spell id, then asks the client by name (`C_UnitAuras.GetAuraDataBySpellName`, `AuraUtil.FindAuraByName` fallback), using only whether an aura is found and never one of its fields. Same for the player's own buffs.

## ####################################

## CHANGELOG 1.2.9

#### Unit frames: "Forever" look

- **New** - `Modules/Interface/UnitFrames/Units/ForeverStyle.lua`: a second look for the unit frames, `unitFrames.style` = `"tmf"` (default) or `"forever"`, chosen in Frames > Shared style. Same engine and settings; the file only dresses the frames: a name strip above the health bar (class colour for players, reaction colour for NPCs, toned down; name in gold), health and power texts centred, bronze outer and gold inner border, gold separators between the rows, and a level medallion outside the frame (left of the player, right of the target and focus; difficulty colour, "??" for skull levels). Target of target and pet get a thinner strip and no medallion. No portraits.
- **Changed** - After the first in-game test (it looked like the TMF frames plus a strip, at the TMF sizes, and the player strip stayed empty with "show name" off): the Forever look now has its own compact sizes through `UF.ForeverSettings` (a proxy read through to the unit settings, so the saved TMF sizes are untouched): 170 x 48 for player, target and focus (strip 14, health 16, power 9), 110 x 34 for target of target and pet (12 / 10 / 4); a unit with its power bar off keeps it off. Dark background with a 1px gold border and a bronze edge outside, bars inset by 3px and 2px dark gaps between the rows instead of separators; the TMF info bar is hidden; health text forced to "current / max" and power "current / max" on the bar (`UF.ForeverPowerText`); the strip always shows the name (`UpdateName` hands over to `UF.ForeverUpdate` before its "show name" check); medallion half over the frame edge.
- **New** - Optional round portrait, Forever look only (`unitFrames.foreverPortrait`, off; player request): a 2D portrait (`SetPortraitTexture`) in a bronze and gold ring against the frame, left of the player, right of the target and focus; the level medallion then sits on its lower outer edge. Refreshed on target / focus change, `UNIT_PORTRAIT_UPDATE` and `UNIT_MODEL_CHANGED`. Not drawn on target of target and pet, never in the TMF look.
- **New** - Forever sizes per frame (the sliders of the Player / Target... pages only set the TMF look): `unitFrames.foreverSizes[unit] = { width, name, health, power }` over the defaults, fonts following the strip and health heights. Frames > Shared style shows a "Forever sizes" card when the Forever look is chosen (choosing the look rebuilds the page): a frame selector (player, target, focus, target of target, pet), four sliders and a "default sizes" button. The unit pages say where the Forever sizes are while that look is on.
- **Fixed** - The name strip looked split in two bands: the darker half-height shade had a hard edge. It is now a smooth vertical gradient over the whole strip, with a faint 1px highlight on top.
- **Changed** - `UF.ApplyVisuals` calls `UF.ForeverPre` before the AstralForge registry (room for the strip: the health bar moves down, the frame grows) and `UF.ForeverPost` after it (name into the strip, texts centred, decoration). `UpdateName` / `UpdateLevel` show the name alone and leave the level to the medallion in that look. Switching look needs no `/reload` (out of combat, like every frame refresh); back to "TMF", the name and level go back to the registry. The configuration previews keep the TMF look.

#### Dungeon codex: Loot tab

- **New** - `Modules/QOL/Forever/DungeonLootData.lua`: the dungeon loot of ForeverLoot 1.12.1 by Ethan Elliott (data of 2026-11-04, built by ForeverLoot from Wowhead, wowtbc.gg, Mobalytics and cMaNGOS), **used with the author's permission**, credited in the file header and in the tab. Generated by `Tools/build_loot.py`: dungeon bosses only, mapped onto the codex keys; Scarlet Monastery, Dire Maul, Stratholme and Blackrock Spire are split by wing (event bosses and trash go to every wing). 35 codex entries, 297 boss entries, 1 407 items, 142 KB (ForeverLoot's whole data file is 1.7 MB). An offline fallback (quality, icon, English name and type) shows until the client knows an item.
- **New** - Codex, third button "Loot (n)": opens the loot in a window of its own (440 x 500) in place of the codex, with a scroll bar usable with the mouse alone (arrow buttons that repeat when held, click on the track for a page, draggable thumb; the wheel works too) and a "Back" button that returns to the codex where the window was; `/codex` closes it, Escape too. Boss headers (event / rare / summoned... tags), then their items: icon, name in the quality colour, slot and type, all from `C_Item` in the client's language. Hover: item tooltip; shift-click: link; ctrl-click: dressing room (`HandleModifiedItemClick`). Refreshed on `GET_ITEM_INFO_RECEIVED`. The new Forever dungeons with no known loot yet say so.
- **New** - "For me" switch (`dungeonCodex.lootMine`, off): keeps what the class actually uses, not all it can wear. Armour: its own type only (cloth for priest, mage, warlock; leather for rogue, druid; leather then mail at 40 for hunter, shaman; mail then plate at 40 for warrior, paladin), judged at the higher of the player's level and the item's required level (the dungeon's minimum while the item is unknown). Shields and relics for the classes that use them, the class's weapons (`GetItemInfoInstant` subclasses). Rings, necks, trinkets, cloaks and non-equipment always stay.
- **New** - "Loot: boss (dungeon)" on item tooltips (`TooltipDataProcessor`, `dungeonCodex.lootTooltip`, on); stands down when ForeverLoot is loaded, which shows its own.

#### Quest tracker

- **New** - Unfinished quests (the "Quests" bucket) are grouped by zone, under small gold sub-headers with their count (player request: two Elwynn Forest quests and four Westfall quests were mixed). The zone is the quest log header above the quest (`C_QuestLog.GetInfo` `isHeader`, `GetQuestLogTitle` fallback), so zones follow the order of the log; a quest found under no header goes to "Other". Ready-to-turn-in quests keep their own bucket, collapsed or folded buckets are left as they were. Option "Group quests by zone" (`objectiveTracker.groupByZone`, on), bucket mode only.
- **New** - Each zone folds and unfolds on a click, like the buckets (`objectiveTracker.zonesCollapsed`, by zone name, kept across sessions). Plus / minus drawn with Blizzard's textures. The Show hooks of the blocks and of their item buttons now ask `IsBlockCollapsed` (bucket or zone folded), so Blizzard's re-Show cannot bring a folded zone back, in combat neither (alpha until the deferred pass).

#### Camp HUD

- **Changed** - The ring is now drawn with round textures instead of `Ring.tga`: a thin gold ring (2px, bronze edge) around a full dark ember disc with a warm heart, so the square fire icon no longer shows behind the flames (its mask did not take on every client). The icon, when the animated flames are off, is cut round with `SetPortraitToTexture` (mask as fallback); with the flames on it stays hidden unless it could be cut round.

#### Bags

- **Fixed** - The apostrophe fix of `Triage.lua` ("Chair croustillante d'araignée" not recognised as wanted by the quest log) was missing from the published 1.2.8; it ships now.

## ####################################

## CHANGELOG 1.2.8

#### Adventure: new spell ranks

- **New** - `Modules/QOL/Forever/SpellRanks.lua` (inspired by AishCore's "New spell ranks", written for TomoMod). On Forever a rank bought at the trainer does not reach the action bars. Per spell name, over the 180 action slots, the highest rank present is compared with the highest rank in the spellbook (`C_SpellBook`, rank from the subtext). Only the slots holding that highest present rank are offered: a lower rank placed beside it (downranking for mana) is never touched, unlike a "replace every lower rank" pass.
- **New** - Spellbook: a gold arrow (gentle bob) on the new rank. Left click replaces the outdated slots (`C_SpellBook.PickupSpellBookItem`, `PlaceAction`, `ClearCursor`; the slot is re-checked first, the cursor must hold a spell) and the icon flies to the button it lands on; right click keeps that rank (`TomoModForeverCharDB.spellRanksKeep`). Hooks `SpellBookItemMixin.UpdateVisuals` / `ClearSpellData` instead of polling the open book. Hidden when AishCore is loaded (its own arrow does the same).
- **New** - Outdated buttons pulse gold on Blizzard's bars, Bartender4, Dominos and any LibActionButton bar (own overlay frames on UIParent, nothing added to the secure buttons). One chat line when the trainer window closes.
- **New** - Mode "auto": the update runs when the trainer window closes, after combat if it closes in one. Nothing is ever replaced in combat. Macros and click casting are not handled.
- **New** - `/tmf ranks` (`/tmf rangs`): status and list; `update` (`maj`) updates everything; `reset` forgets the kept ranks. Options under Adventure > New ranks.

#### Bags: quest items

- **New** - Blizzard's quest art in TomoMod's bags (player report: Blizzard outlines quest items so they are not sold). `TEXTURE_ITEM_QUEST_BORDER` on quest items (`isQuestItem`, `GetContainerItemQuestInfo`) and on any item an unfinished "item" objective of the quest log asks for, matched by name, even when the game does not flag it (cloth, meat...); `TEXTURE_ITEM_QUEST_BANG` on items that start a quest you do not have. The slot edge turns gold too. Bag settings: "Mark quest items" (`bagsV4.slots.questMarks`, on).
- **New** - Bag tooltip: "Quest: <title> (3/8)" for an item the quest log asks for; "Quest item: keep it" on other quest items while a merchant is open.
- **Changed** - `Triage.lua`'s quest log reading now keeps the quest title and the objective's counts (`TR.QuestNeed`, `TR.QuestStatus`) and refreshes the bags when the log changes.

#### Mail

- **Fixed** - Alts tab still empty in 1.2.7. Forever gives every character a first name and a surname ("Abla Stone"); only the pair is unique, and players often keep the same first name on every alt. `UnitName("player")` returns the two halves as two values and only the first was kept, so every alt sharing a first name replaced the others in `alts`, then was hidden as "ourselves": one entry, hidden, empty list. Mail to an alt also went to the first name alone, which is not an address on Forever. Same reading as Postbox and BlazeMail.
- **Changed** - Alt entries are now `Full Name|Ruleset|Faction|Level|Class|GUID`. One entry per GUID or full name. The ruleset (`C_GameRules`: PvE, PvP, RP, RPPvP, Hardcore, or the suffix of the realm text) replaces the realm text, which drifts on Forever; alts of another ruleset or faction are not listed (mail cannot cross them).
- **Migration** - First-name-only entries saved before 1.2.8 are dropped once (`altsVersion = 2`): each character is saved again, with its full name, at its next login. Per-character profiles move from a "Name" or "Name-Realm" key to the full name.
- **Fixed** - "Name-Surname" was cut at the hyphen as if it were "Name-Realm" (send box, recents, guild list, sender class colours). On Forever the first two words are kept and joined by the game's separator (`Constants.CharacterNameSeparatorConsts`); the autocomplete finds "Abla Stone" from "abla-stone".
- **Fixed** - The guild list and autocomplete hid every member sharing the player's first name.
- **Changed** - `/tml alts` also prints both halves given by `UnitName`, the full name, the ruleset and each entry's GUID.

#### Quest tracker

- **Fixed** - In combat the tracker jumped between a few quests and all of them (two player reports, since 1.2.7). The 4000 of room given to `ObjectiveTrackerFrame` was refused under `InCombatLockdown()`, yet Blizzard keeps calling `UpdateHeight` during fights (`OnShow`, and `ManageFramePositions` on shapeshift, pet bar, vehicle...): the height went back to ~800, the blocks that no longer fit were released, and every quest came back after combat. A re-anchor from the `SetPoint` hook in combat could also grow the 4000-high frame around its saved anchor, as in the bug fixed in 1.2.7. The container is not protected (`ApplyPosition` already re-anchors it in combat), so lifting, dropping and pinning now also run in combat, in the same tick as Blizzard's `SetHeight`; they still wait for the end of the fight if `IsProtected()` ever says otherwise.
- **Fixed** - "Max quests displayed" was not applied in combat (`Hide()` waits for the lockdown to lift) and a Blizzard update re-showed every block. Extra blocks are now kept at alpha 0 until the deferred layout.

#### Questie

- **New** - Side by side with Questie (it has a Forever build, `Questie_Forever.toc`). `Core/Compat.lua` reads Questie's AceDB profile live: `QuestieOwnsTracker()` (`trackerEnabled`, default on), `QuestieAutoAccept()` (`autoAccept.enabled`), `QuestieAutoComplete()` (`autocomplete`).
- **New** - Quest tracker: while Questie's tracker is on (it hides `ObjectiveTrackerFrame`), TomoMod installs nothing on Blizzard's tracker: no skin, no extra room, no anchor. Switched on later, the skin and the room are undone once; switched off later, a `/reload` brings TomoMod's tracker back. One chat line.
- **New** - Automatic questing: where Questie's auto accept or auto turn-in is on, the matching part of TomoMod's automation (gossip selection included) stands down, read on every event. One chat line per session.

## ####################################

## CHANGELOG 1.2.7

#### Mail

- **Fixed** - Alts tab empty (player report: a main and two alts, none listed). Forever's realm text can change between sessions (the cluster part of "CAMWOW EU4 Realm 7 PvE"), and the Alts tab, the autocomplete and "send to all alts" kept only the characters whose saved realm text matched exactly. Alts are now matched by name (not ourselves) and faction; one entry per name, so a realm change no longer lists a character twice.
- **Fixed** - A character whose level, class or faction was not known yet when saved was dropped; the save is now retried, and repeated on level up and at logout.
- **Fixed** - Per-character mail settings and recents were keyed "Name-Realm", so a realm change gave the character a fresh, empty profile. They are keyed by name now; an older "Name-Realm" profile is taken over.
- **Fixed** - Guild tab empty when the mailbox opens: the roster was read right after asking the server for it, and the empty result was cached for 10 seconds. An empty read is no longer cached, and the list refreshes on `GUILD_ROSTER_UPDATE`. Offline members are listed (unless "Online only" is ticked): the guild panel's "Show offline members" box is ticked while the mailbox is open and put back afterwards.
- **Fixed** - Recent tab never filled: the name was read from the send box once the letter was sent, when Blizzard has already cleared it. The name given to `SendMail()` is used. Names are trimmed and lose any "-Realm" suffix; recent names take their class colour when known.
- **Fixed** - Guild letter headers broke on names starting with an accented letter.
- **New** - `/tml alts`: what the module sees for this character and the saved character list.

#### Adventure comforts: quest items

- **New** - Lootable quest items sparkle (inspired by ForeverLootSparkles). Sets `outlineModeShowLootEffectWhenDisabled` to 1 through the comfort CVars of `CVarOptimizer.lua` (`cameraFx.lootSparkles`, on by default). The value found before is kept in `cameraFx.orig` and put back when unticked.
- **New** - Graphics presets reset that CVar: `CVAR_UPDATE` on `graphicsQuality`, `raidGraphicsQuality` or the CVar itself re-applies the comfort CVars one second later, and a second pass runs 5 seconds after entering the world (account-synced settings can arrive late). In combat it waits for the fight to end, as before.
- **Note** - The outline mode (`graphicsOutlineMode`, and with it the Self Highlight outline) is not touched. Unticking only takes effect after restarting the game (`/reload` is not enough); a chat line says so.

#### Quest tracker

- **Fixed** - Not every quest showed, even with "Max quests displayed" at 0 (player report). Blizzard's tracker only builds the blocks that fit in `ObjectiveTrackerFrame`'s own height (`CanFitBlock` against `GetAvailableHeight`); that height is the space down to the bottom of the screen in the default Edit Mode place, else the Edit Mode "Height" slider (400 to 1000). Blocks that did not fit were never created, so the bucket layout had nothing to place. The container now gets 4000 of room after every `UpdateHeight` and on each layout pass, out of combat. It is not mouse-enabled and TomoMod draws its own panel, so nothing changes on screen.
- **Fixed** - The tracker disappeared with that change: it grew around its saved anchor (often `RIGHT` or `CENTER`), which pushed its top edge, and the panel attached to it, above the screen. The top edge is now pinned (re-anchored by `TOPLEFT`) before the room is added, and positions are applied and saved at Blizzard's own height, as before. A position saved while the tracker was broken may need "Reset position".

## ####################################

## CHANGELOG 1.2.6

#### Commands

- **Changed** - The main command is `/tmf` (TomoMod Forever's initials) instead of `/tm`; every sub-command follows (`/tmf layout`, `/tmf vol`, `/tmf tri`, `/tmf camp`, `/tmf niveaux`...). `/tm` and `/tomomod` stay as aliases, so habits and older notes keep working. Every help text, tooltip and chat message now says `/tmf`.

#### Dungeon Codex: where quests start

- **New** - Dungeon quest tooltips say where the quest starts (giver, zone and coordinates, or the item that starts it), who to turn it in to, and the quests to do first, each ticked when done (player report: Hall of Thanes had a quest that only appears after a chain started by an item). Data for the 349 dungeon quests, the 270 elite quests and every quest of their chains, 1086 quests in all (`DungeonQuestPlaces.lua`), read from each quest's foreverchanges.pro page by `Tools/parse_quest_pages.py` and generated by `Tools/gen_questplaces.py`.
- **New** - A quest whose chain is not done is shown greyed with "Needs: <first missing quest>" and listed after the quests you can take.
- **New** - Click a dungeon quest for a waypoint: to the first quest of its chain still to do, else to its giver; when an item starts the quest, to the NPC it is brought to. 231 dungeon quests have their giver's position, 253 their turn-in's.
- **Fixed** - Elite tab: an elite quest showed "To take" while a quest of the same name was in the quest log (player report: The Defias Brotherhood). Chains of same-named quests are several quests: the log held step 1, the elite quest is step 6. Elite quests now get their chains too (174 of them, 272 more chain quests read), and a quest whose chain has a step in the log shows "Chain in progress: step n of m"; clicking it leads to where that step is turned in.
- **Changed** - In chain lists, a step in the quest log shows the quest log icon.
- **Note** - Where an item that starts a quest drops is not in the data (the site describes it for only 4 of 36 such quests).

#### World Map

- **Fixed** - Zone level ranges never showed (player report). Blizzard's map label keeps its text in `labelInfoByType[type].name`; 1.2.5 read a `.label` field that does not exist, so it never found a name to extend. The label is now rewritten with Blizzard's own fields (name, description, colours, texture). Blizzard adds the range itself when `C_Map.GetMapLevels` gives one; Forever gives none, so the ranges come from TomoMod's Classic table (Forever's new zones have no range yet).
- **Changed** - If the map label is not built yet at login, the hook is tried again when the world map opens.
- **New** - `/tm maplevels` (or `/tm niveaux`): whether the label is hooked, and the levels of the open map and its zones (game / table).

## ####################################

## CHANGELOG 1.2.5

#### Party Frames: mana

- **Changed** - The resource bar showed only for members with the HEALER role, which is rarely set on Forever, so most groups saw no mana at all. New "Resource bar for" setting: every mana user (default), healers only, or everyone (rage, energy...).
- **New** - Mana in % on the health bar, bottom right: blue, orange under 40%, red under 20%; hidden for disconnected or dead members. Druids switch with their form (`UNIT_DISPLAYPOWER`).

#### World Map: zone levels

- **New** - Hovering a zone on a continent map adds its level range to the name, coloured like quests for your level (red too high, orange right for you, green easy, grey too low); on a zone map, the zone's own range follows the area name. Ranges from the game (`C_Map.GetMapLevels`), a Classic table as fallback. Idea from OpenMap (MIT). Option "Zone levels on the map" on the Adventure comforts page, on by default.

#### Chat

- **New** - Sidebar button (open book icon, a texture) that opens the dungeon codex; added after "Copy" in existing layouts, can be hidden in the chat settings.

#### Dungeon Codex: elite quests

- **New** - "Elites" tab next to "My level" and "All": the zones with elite quests for your faction, by level (level range of their elite quests, coloured like the dungeons). 270 elite quests over 42 zones (`EliteQuestData.lua`), the quests foreverchanges.pro marks Elite on its zone pages, dungeons and raids left out; generated by `Tools/gen_elitequests.py` from `Tools/elite_quests.txt`. Thousand Needles and Mount Hyjal could not be read from the site and are not listed yet.
- **New** - Selecting a zone lists its elite quests: in your quest log first, then still to take (by level), then done, with the level, the minimum level, "Both factions" for shared quests and the game's own state icons. The header counts what is left to do. "Open map" opens the zone.
- **New** - Click an elite quest for a waypoint to its giver: 233 quests have the giver's position, 28 more (started by an item, or giver not placed) lead to the turn-in, 9 have none. Positions come from each quest's foreverchanges.pro page (`Tools/elite_quest_pins.txt`, read by `Tools/parse_quest_pins.py`); the tooltip names the turn-in NPC when it differs.
- **New** - Quest tooltips in the codex show the minimum level and, for elite quests, that they are group quests.

## ####################################

## CHANGELOG 1.2.4

#### Dungeon Codex

- **New** - "Route" and "Quests (n)" tabs in the dungeon detail. The Quests tab lists the dungeon's quests for your faction: 402 quests over the 35 dungeons and wings (`DungeonQuestData.lua`), compiled from the public Forever databases foreverchanges.pro and wowforevertalents.com, generated by `Tools/gen_dungeonquests.py` from `Tools/dungeon_quests.txt`.
- **New** - Each quest shows its state read from the game, with the game's own icons: in your quest log first, then still to take (by level), then done. The count on the tab is what is left to do. Level in red when above you, quest giver (or the item that starts it), "Both factions" for shared quests.
- **New** - At login (not after a /reload), one chat line points to `/codex` for the dungeons, their routes and their quests, in the six languages. Can be turned off on the codex page.
- **New** - Titles in the client's language when it knows the quest, the English name otherwise. Tooltip: level, giver, the quest it comes after, state and quest ID. The list follows the quest log live (accepted, turned in, abandoned).

#### Bags: what to throw away, what to loot

- **New** - `Triage.lua` ranks the items of your regular bags from the cheapest to sell (vendor price x stack) to the dearest. Never ranked: items pinned in TomoMod's bags (middle click), quest items, items an unfinished objective of your quest log asks for (read by name, French "Item : 3/8" included), items with no vendor price, ammunition, and anything above green.
- **New** - In TomoMod's bags, the cheapest items carry a gold number on a dark plate, bottom left, with a gold edge (1 = first to go). Shown when the bags are nearly full (the bag space alert threshold), always or never; 1 to 10 numbered items (5 by default). With the loot window open on full bags, every item paired with a loot is numbered.
- **New** - Loot window, full bags: the dearest loot is paired with your cheapest item, the next with the next, and so on. Loot worth more than its pair, or needed by a quest, gets a gold coin (a texture, not a font symbol). Loot that fits on a stack you already carry needs no room and is left out.
- **New** - Tooltips: "To throw away #3 - value" on ranked bag items; on loot, "Worth it: drop X (value)" or "Worth less than X".
- **New** - The bag space banner adds "N to throw" past its threshold.
- **New** - Settings on the Adventure > Bag space page; `/tm tri` lists the five cheapest items and what the quest log asks for. Works with Blizzard's bags too (coins, tooltips, banner); the numbers need TomoMod's bags.

## ####################################

## CHANGELOG 1.2.3

#### Pet Happiness

- **Fixed** - The happiness icon could change colour while Blizzard's pet sheet did not (player report). It only looked for the old global `GetPetHappiness`, which Forever does not have, so it always fell back to an estimate from the hidden happiness gauge. It now reads the game's own state from `C_PetInfo.GetPetHappiness` first, the value Blizzard's sheet shows; the gauge estimate remains a fallback for a client where the state is missing or secret.
- **New** - With the game's state readable, the tooltip shows the pet's damage percentage again.
- **Changed** - `/tm pethappy` reports both `C_PetInfo.GetPetHappiness` and `GetPetHappiness`.

#### Flight Timer

- **New** - Every Forever flight route is built in (`FlightData.lua`: 295 routes, 75 flight points), generated from the game's TaxiPath, TaxiPathNode and TaxiNodes tables of build 1.60.1.70862 by `Tools/gen_flight.py`. Each route's length is the curve a flight path mount follows through the path's waypoints.
- **New** - The bar counts down from the very first flight of a route, and the flight master's map shows each destination's duration before you leave, routes with stops included.
- **New** - Durations are the length divided by the flight speed. The speed starts at 30.4 yd/s (Classic flight times measured by the community) and fits itself to your own flights: the median of your last 9 normal landings on known routes. Frequent Flier is still converted. A cut flight (landed far too early) teaches nothing.
- **Changed** - Order of the sources: a time learned on the exact route first, then the built-in length, then an estimate from learned pieces ("≈"), then measuring.
- **New** - Flight points are matched through the taxi map API, or by their position when it does not say.
- **New** - `/tm flight` (or `/tm vol`) prints the data build, the speed in use and how it was fitted, and with a flight master's map open, which destinations have a built-in time.

## ####################################

## CHANGELOG 1.2.2

#### Class Trainer Reminder

- **New** - The spells of every Forever class trainer are built in (`TrainerData.lua`, 9 classes, levels 1-60). The panel now lists what you can learn from level 1, without a first visit, and checks each spell against your spellbook: a spell you already know, or a higher rank of it, is left out; a spell missed at an earlier level stays listed.
- **New** - A spell line opened by a talent, a race or a quest (first trained rank above rank 1, or a price far below the level's) is only listed once you know the spell, so other races' spells and untaken talents do not show.
- **Changed** - The list read at the trainer now refines the built-in one: real prices (reputation discounts) and the spells the built-in list cannot place (talent ranks with no spell ID, your race's spells). The "new spells are probably waiting" message only remains for a class without built-in data.

#### Graphics

- **New** - Adventure > Graphics page: nine optional CVars for a prettier picture, all off by default (each costs frames): `groundEffectDensity` 256, `groundEffectFade` 370, `groundEffectDist` 500, `ResampleAlwaysSharpen` 1, `lodObjectFadeScale` 200, `lodObjectCullSize` 8, `terrainLodDist` 1000, `reflectionMode` 3, `weatherDensity` 3. "Turn all on / off" buttons.
- **New** - Same mechanism as the camera options: the value found before the first change is kept and put back when unticked (your own setting, not a fixed default), ticked settings are applied again at each login, changes wait for the end of combat, and a CVar the client does not have is ignored.

#### World Map

- **New** - Adventure comforts > World map: "Show unexplored areas" draws the areas you have not explored yet on the world map, so you can see where to go before you have been there. Discovering an area (and its XP) is unchanged.
- **New** - "Tint unexplored areas" (on by default) and a tint colour tell them apart from the areas you already discovered.
- **New** - The areas come from the game's own WorldMapOverlay / WorldMapOverlayTile tables for Forever (84 maps, 1073 areas, `MapRevealData.lua`) and are cut into tiles the way the game cuts them. Blizzard's exploration pin is only hooked: explored areas are still drawn by the game.

#### Camp HUD

- **New** - Camp spell IDs built in (gathered from Wowhead): the "campfire nearby" aura, the two "welcoming campfire" auras (the minute by the fire), the shared camp cooldown, the three campfires and the eleven camp objects with their bonuses and tier 2 / 3 variants.
- **New** - The HUD also shows while the game's own "campfire nearby" aura is on you. A fire you light keeps the HUD within its own radius (12 yd at least, 30 for companion and specialist fires); a fire you point at, within 20 yd of where you pointed from (40 for the bigger fires), so you can walk up to it.
- **New** - `/tm camp` prints what the camp HUD sees: camp radius and distance, camp auras on you, last fire pointed at, interacted with or lit.
- **New** - Camp bonuses are recognised by ID and listed first (in gold in the tooltip), even when you already had them on arrival; other buffs gained at the fire still follow. The camp auras themselves are no longer counted as bonuses.
- **New** - Outside the fire's minute, the HUD says when camp bonuses are ready again.
- **New** - Pointing at a camp object adds its bonus to the tooltip (name and the game's own description, in every language), with "Bonus active" or the camp cooldown left.
- **Changed** - The localized word "campfire" stays as a fallback for any fire the list does not know.

#### Chat

- **Fixed** - Whisper tabs (and any temporary chat window) never showed in the TomoMod tab row: their name was read from the saved chat windows, which only know the ten permanent ones. Blizzard's own tab then stayed visible behind the panel. Tab names now come from the native tab, so every docked window gets its TomoMod tab.
- **Fixed** - Windows docked after login (a new window, a whisper tab) were left out of the TomoMod chat and stayed behind it: Blizzard marks a docked window with `isDocked = 1`, and the chat tested `isDocked == true`.
- **Fixed** - The open tab follows Blizzard's selection wherever it comes from (a click, closing the open tab, a whisper tab Blizzard selects), so TomoMod always shows the window you type into.
- **Changed** - An incoming whisper's new tab gets its tab and unread dot without pulling you off the tab you are reading, as in Blizzard's chat.
- **Changed** - Tabs follow the order of Blizzard's dock instead of the window number.
- **Fixed** - Closing a tab could bring back the Blizzard tab art of another tab behind the TomoMod row.
- **Fixed** - Chat windows created after login (numbered past 20, or after the first scan) were not mirrored, and their input box kept Blizzard's art.
- **New** - A "+" button after the last tab opens a menu of ready-made tabs: Guild (guild, officer, achievements), Group (party, raid, raid warning, instance), Whispers (whispers and Battle.net whispers), Trade (while you are in the channel) and Loot (loot, money, currency), plus a field to name any other tab. A preset whose tab is already open is not listed; when Blizzard's ten windows are all used, the menu says so. The new tab is created by Blizzard's own function and selected.
- **New** - When the tabs no longer fit even at their narrowest, the last ones go into a list behind a "more" button at the end of the row (the open tab always stays visible); the button shows a dot when a hidden tab has unread messages. Before, extra tabs ran past the edge of the panel.
- **Changed** - The "+", the "more" button and the unread dots are drawn with textures instead of characters, so a font without these symbols cannot turn them into boxes.

## ####################################

## CHANGELOG 1.2.1

#### Bag Space

- **New** - Adventure > Bag space: an animated banner in the Forever palette warns you when your bags are nearly full. It pops in, the bar and the percentage count up, and past the threshold the bag icon shakes and the border pulses (orange, red when full). Fades out after a few seconds; the timer waits while the mouse is over it.
- **New** - Shown at login (a few seconds after the loading screen, not after a /reload) when past the threshold, so you sell before heading out; and while playing, once when loot crosses the threshold and once more when the last slot goes. Re-arms when you free space. An alert raised in combat waits for the end of the fight.
- **New** - Free slots out of total, number of grey items and their vendor value. Only regular bags count: quivers, ammo pouches and soul bags cannot take your loot.
- **New** - Threshold (50 to 100 %, 90 by default), time on screen, size, sound, grey items on / off. Left click opens the bags, right click closes the banner. Movable from the move mode.

#### Class Trainer Reminder

- **New** - Adventure > Trainer reminder: on level up a small, discreet panel lists the spells waiting at your class trainer, with icon, name, rank and price, and the total (in red when you cannot afford it). Up to 8 rows, then "+ N more".
- **New** - The list is read at each visit to your class trainer, future spells included with their required level, and kept per character (TomoModForeverCharDB). After one visit every level up shows what just became available. Before the first visit, even levels show a short generic reminder (option).
- **Changed** - The trainer window filters are switched on for the read and put back as they were. Profession and pet trainers are ignored. The list follows each purchase, "Train all" included.
- **New** - Also at login when spells are waiting (option). Hides when you talk to the trainer, after a delay (0 = until the visit) or on right click. Waits for the end of combat. Movable from the move mode.

#### Dungeon Codex

- **New** - Adventure > Dungeon codex (`/codex`): the 35 dungeons of WoW Forever (28 instances, wings listed apart), levels 13 to 60, with the live Forever level ranges and the 9 new Forever dungeons marked.
- **New** - "My level" shows the dungeons for your level and those within two levels; "All" lists every one. Each entry gives the level range, zone, a warning when it lies in the other faction's land, the route for your faction step by step, and buttons to set a waypoint on the entrance or open the zone map.
- **New** - Entrances come from Forever guides when published, else from their Classic position (marked approximate). Krol'dok Stronghold, Blackmaw Hold and Shaper's Terrace are not placed yet.
- **New** - Calibration: `/codex set <key>` saves the entrance where you stand (profile override) and prints the line for the data file; `/codex here`, `/codex missing`, `/codex keys`, `/codex reset <key>`.
- **Changed** - Zones use the Classic map IDs; when one does not match on the client, the zone is looked up by name in the client's map tree.
- **New** - Optional chat line on level up when a dungeon comes within reach.

#### Pet Happiness

- **New** - Unit frames > Pet: a happiness icon for hunter pets beside the pet health bar, with Blizzard's happy / content / unhappy faces and a border in the matching colour. Blizzard's own face disappears with the default pet frame, so TomoMod now carries its own.
- **Changed** - On Forever `GetPetHappiness` does not exist and happiness is a secret pet power (`Enum.PowerType.Happiness`): the face is picked C-side through colour curves on `UnitPowerPercent`, so the value never reaches Lua. Classic thresholds (thirds of the gauge). Where `GetPetHappiness` is readable, it is used directly.
- **New** - The tooltip shows the pet's diet. The icon can be moved in move mode (shown as "happy" while unlocked) and turned off from the Pet page. `/tm pethappy` prints what the client exposes, to diagnose an empty icon.

#### Fixes

- **Fixed** - Group manager skin: clicking the side tab no longer raises ADDON_ACTION_BLOCKED in combat. The tab is now visual only and Blizzard's own toggle takes the click (secure path), its hit area widened to cover the tab.
- **Fixed** - Reputation bar and fast loot: their frame shared the global name of their module, so once the frame existed the options toggle (and, for the reputation bar, locking in move mode) stopped working. Each frame now has its own name.

## ####################################

## CHANGELOG 1.2.0

#### Mail (TomoMail)

- **New** - Comfort > Mail: TomoMail 2.2.0 is now part of TomoModForever, in the Forever palette (antique gold, aged bronze, off-white, Poppins). Mail window with Inbox and Send tabs, inbox filters (players, auction house, system) and "Take all", reader with reply / delete, contacts panel (your characters, guild A-Z with online status, recent recipients), send to every alt at once, recipient autocomplete and the reskin of Blizzard's mail frames.
- **Changed** - Uses the existing "Mail skin" switch (mailSkin.enabled), which had no module behind it until now. Changing it needs a /reload.
- **Changed** - Alts, recent recipients and display options live in their own SavedVariable (TomoModForeverMailDB), outside TomoMod profiles. `/tml` still opens the full mail settings.
- **Changed** - If the standalone TomoMail addon is enabled too, the module pauses with one chat line instead of skinning the mailbox twice. The Mythic+ keystone library TomoMail bundled is not included (unused by mail, and Forever has no keystones).
- **Changed** - Listens to MAIL_SHOW / MAIL_CLOSED as well as the interaction-manager events, so the mailbox opens the same on every client.

#### Flight Timer

- **New** - Adventure > Flight timer: a bar during flights with the destination and the time left, in the Forever palette. Movable from the move mode, size, width, drain or fill.
- **New** - Times are learned: the first flight on a route counts up ("measuring") and is saved on landing; after that the bar counts down. A route never flown whole but made of known pieces gets an estimate marked "≈".
- **New** - The flight map tooltip shows the duration of each reachable destination.
- **Changed** - Learned times live in their own account-wide SavedVariable (TomoModForeverFlightDB), shared by every character and untouched by profile swaps or resets. Frequent Flier flights are stored at normal speed. Early landings, summons, battleground ports and deaths are never saved. A /reload in flight keeps the bar.

#### Adventure Comforts

- **New** - Adventure > Adventure comforts: accept resurrections automatically, unless the caster is in combat (option), with an optional chat line.
- **New** - Hide the red error text and its voice, always or in combat only; important messages (bags full, quest log full, dead...) can be kept. UIErrorsFrame only stops listening to the event: no Blizzard script is replaced.
- **New** - "Train all" button at trainers: learns every skill you can afford, cheapest first; its tooltip shows the count and the cost. Hidden at pet trainers.
- **New** - Max camera zoom, no drunken haze, no grey death screen (CVars, in CVarOptimizer). Unticking puts back the value found before.

## ####################################

## CHANGELOG 1.1.3

#### Action Bar Skins

- **New** - Combat > Action bars: skins for Blizzard's own action bars, picked from live tiles that show each style: Forever (aged bronze), Pixel, Thick border, Shadow, Glass and Round. The choice applies to the real bars at once.
- **New** - Border colour from the skin, your class or a custom colour; keybind text on / off and size, macro names on / off, charge count size, icon zoom, and an option to hide the main bar's ornaments.
- **Changed** - Look only: no button is moved, resized, shown, hidden or given an attribute, so the secure action bars are never tainted. Position and size stay in the game's Edit Mode. New layers are created out of combat; a change made in combat lands when combat ends.
- **Changed** - The green "equipped item" outline and every Blizzard state (range, usability, cooldown, proc glow) are kept.
- **New** - When the bars show, per bar (bars 1 to 8, pet, stance): on mouseover, and / or in combat or with a target (either condition shows the bar). Hidden opacity and fade time are adjustable. Alpha only: keybinds keep working on a hidden bar, and every bar shows while Edit Mode or the move mode is open, or while a spell or item is on the cursor.

#### Waypoint

- **Changed** - Every part of the waypoint takes the WoW Forever palette: antique-gold ring, arrow and beam, aged-bronze centre dot, golden-yellow distance and off-white destination name. The off-screen arrow has new gold artwork with an off-white edge, and the beacon arrow a neutral version that follows the chosen colour.
- **Changed** - The beacon ring is half its old size (16 px by default, adjustable from 8) and the square in its centre is gone. Profiles on the old 32 px default switch to 16 once.
- **Changed** - Profiles still on the old cyan or teal stock colour switch to antique gold once; a colour you picked yourself is kept. A "Forever colours" button on the Waypoint page brings the palette back.

#### Objective Tracker

- **New** - A "-" / "+" button on the tracker header folds the whole tracker down to its header, and unfolds it again. Quest buckets and their headers are hidden while folded; the choice is saved. A scenario / delve block stays visible. With buckets turned off, Blizzard's own collapse is used.

#### Chat

- **Fixed** - Clicking a name or a link in the TomoMod chat raised a Blizzard error ("editBox" nil): the link is now handed to the real chat window, so whispering a name or linking into chat opens its input box.
- **Fixed** - A chat tab created by the player (new window, whisper tab) was not picked up by the TomoMod chat and sat behind it. New docked tabs now appear in the TomoMod tab row and are selected, as in Blizzard's chat. Closing or undocking a tab updates the panel too.

#### Bags

- **Fixed** - Middle-click on an item in the bags pins or unpins it again. The click is read without touching Blizzard's secure item button, so using items stays untainted. The item tooltip shows the hint.

#### Edit Mode

- **New** - TomoLayout can select every movable TomoMod element, not only the main frames: chat, bags, auras, frame anchors (loot frame and other Blizzard windows), tooltip, reputation bar, camp HUD, spell bars and so on. Click or drag one to select it; nudge arrows, Center X / Y and the grid magnet work on all of them. Such elements keep saving their position their own way, as if dropped by hand; Reset stays available for layout anchors only. Blizzard's own windows are never picked.
- **New** - Grid magnet: after a drag, the closest edge or centre of the element snaps onto a grid line when it lands within 10 units of one. "Magnet: ON / OFF" in the TomoLayout panel; it follows the grid (no snap when the grid is off). Hold Shift while releasing to place freely. Nudge buttons and plain clicks never snap.

#### Settings Window

- **Fixed** - Texts could overlap in a narrow window (reported on Comfort > Companion): checkbox labels now wrap onto a second line instead of running into the next column, slider labels stop before the value badge, info texts measure their height from the width they will really get, and resizing the window rebuilds the open page (cached pages rebuild when next opened).

## ####################################

## CHANGELOG 1.1.2

#### Healer Indicators

- **New** - Group & Raid > Healer indicators: the healer editor of the old Party & Raid Studio is back as a regular page. Pick Party or Raid and a class, tick the spells to show (heals over time, shields, beacons, markers, externals) and drag each icon onto a live preview of the cell.
- **New** - Per spell: icon size, anchor point and X / Y offset, applied live. "Reset its position", "Starter layout" and "Reset this class" are available, with "Healer specialization only" and "Remaining duration" switches.
- **New** - The Party and Raid pages have a "Place my heals on the frame..." button that opens the editor on the matching frame type.
- **Changed** - Only Priest, Druid, Paladin and Shaman are offered: Monk and Evoker were removed from the editor and from the indicator engine, as they do not exist on Forever.
- **Changed** - Old links to the healer studio now open this page.
- **Fixed** - The Healer indicators page could fail to build ("Font not set") when a spell icon was shown on the preview.

#### Party Frames

- **Removed** - The enemy arena frames, with their module, mover, layout anchor and option. There are no arenas on Forever; their saved settings are dropped once. This also ends the "action blocked" errors they raised when laid out in combat.
- **Removed** - The class cooldown icons (interrupt and battle-rez) on party frames, with their module, options, installer step and preset entries. Their saved settings are dropped once. The raid battle-rez counter is unchanged.
- **Fixed** - Party (5) > Name and icons: the text size slider only changed the preview. The real frames now follow the font and size live, like the raid frames.

#### Nameplates

- **New** - Target arrows card: show or hide the arrows on each side of the target, five styles (Classic, Chevron, Triangle, Double, Glowing), size, gap, colour, and placement around the name or around the health bar. The four new arrow textures are original.

#### Waypoint

- **New** - Comfort > Waypoint: a master switch, plus separate switches for the in-world beacon and the tracking arrow at the screen edge. A part that is off gives Blizzard's own marker back.
- **Fixed** - The waypoint's "enabled" setting was saved but never read; turning it off now hides the TomoMod waypoint.

#### Player Frame

- **Changed** - The Blizzard aura frame options (manage, buffs, debuffs) moved from Interface > General to My frames > Player.

#### Settings Window

- **New** - The settings window pages and the Adventure modules (Camp HUD, Edge XP bar, Missing buffs) are translated into German, Spanish, Italian and Portuguese (BR), in addition to French and English. Spanish (Mexico) uses the Spanish texts and Portuguese (Portugal) the Brazilian ones.
- **Changed** - The Edge XP bar groups thousands with a dot in German, Spanish, Italian and Portuguese.
- **Changed** - When a page refreshes itself (for example when selecting a spell on the healer page), it keeps its scroll position and no longer replays the page glide.

## ####################################

## CHANGELOG 1.1.1

#### Camp HUD

- **Fixed** - The camp HUD only appeared while sitting. The client puts its "campfire" aura on the player only when seated, and the HUD relied on that aura alone. It now appears as soon as you reach the fire.
- **Fixed** - The camp HUD stayed on screen after walking away from the fire, as long as the one-minute rest aura was still running. It now hides about 2 seconds after you leave.
- **Changed** - The camp spot is recorded from four signals: sitting at the fire, pointing at it with the mouse, a fire in soft-interact range, or lighting one yourself. The HUD stays while you are within about 12 yards of that spot (20 yards when the fire was only pointed at from a distance) and follows the distance twice a second.
- **Changed** - Hovering the Campfire spell on an action bar or in the spellbook does not count as being at a fire.
- **Changed** - In instances, where the client hides positions, the HUD falls back to the sitting aura as before.

#### Release Notes And Version Metadata

- **Changed** - Every `.toc` declares version 1.1.1.
- **New** - The What's New popup has a 1.1.1 entry, translated into all six languages (enUS, frFR, deDE, esES, itIT, ptBR).

## ####################################

## CHANGELOG 1.1.0

#### Settings Window (GUI v2)

- **New** - The `/tm` window was rebuilt from scratch. It opens at 780 x 600 (was 1240 x 820), is resizable, and docks to the right edge of the screen so the frames being edited stay visible. "Dock" switches between the right and left edge; dragging the title bar frees it.
- **New** - Every setting is applied to the live UI as it changes, with an "Applied" confirmation. Settings that resize protected frames wait for the end of combat and say so.
- **New** - See-through mode: the window fades while a slider is dragged and while Alt is held, and (optional, on by default) while the mouse is away from it.
- **New** - "Show me": every frame page has a button that outlines the real frame on screen, and pulses it automatically when the page opens. Hovering a page in the sidebar does the same.
- **New** - Live previews while a page is open: five stand-in party members when you are solo, a 20-member raid grid outside a raid, and castbars without casting.
- **New** - Simple / expert mode. Simple mode keeps each page to the essentials; expert mode adds text placement, enemy buffs, size by raid size, spark styles, battle-rez counter and the rest.
- **New** - Search covers every page and every option: a result opens its page, switches to the right tab, scrolls to the setting and highlights it.
- **New** - Home page written for new players: "What do you want to do?" tiles, module switches in plain words, ready-made styles and help.
- **Changed** - The sidebar is grouped into collapsible sections: My frames, Party & raid, Combat, Adventure, Interface, Comfort and Tools.

#### Studios Removed

- **Removed** - `TomoModForever_AstralForge`, `TomoModForever_GroupStudio`, `TomoModForever_ResourceCastStudio` and `TomoModForever_CDStudio`, with the shared Studio window (`Core/Forge/ForgeStudio.lua`). Delete these four folders from `Interface\AddOns`.
- **Changed** - Their settings are now regular pages: Player, Target, Target of target, Focus, Pet, Boss, Shared style, Castbars, Resources, Party, Raid, Nameplates and Spell bars.
- **Changed** - The EditMode gear, `/tm` shortcuts and every old link open the matching page instead of a Studio.
- **Changed** - Saved element positions and healer layouts keep working. Editing healer layouts per class is no longer offered.

#### Player Frame

- **Changed** - The player mana / energy bar is 10 px high by default (was a 2 px line). Profiles still on 4 px or less move to 10 px once; any other value is kept.
- **Changed** - The power bar text now scales with the bar height.
- **New** - Player page: "Where should my resource go?" switches between the player frame and the middle of the screen.

#### Adventure (new modules, written for TomoModForever)

- **New** - Camp HUD: near a campfire a round HUD appears; click it to sit. The ring fills while the fire's timed aura runs and the buffs gained at the camp are shown around it. Detection uses aura names, so it works in every client language.
- **New** - Edge XP bar: a full-width bar on the top or bottom edge with rested segment, 10 % ticks, level badge, "+xp" on each gain, and a hover panel with XP per hour, time to next level and the quests ready to turn in. Shows the watched reputation at max level. Modes: always, after a gain, or on hover.
- **New** - Edge XP bar: the level badge is centered on the bar by default, with a left / center / right option.
- **New** - Edge XP bar: Blizzard's own XP bar is hidden while it is on (option, on by default). It is hidden by alpha and re-hidden after every Blizzard layout, so no taint.
- **New** - Missing buffs: an icon appears when one of your class self-buffs, auras, aspects or weapon enchants is not up; click it to cast. Each rule can be turned off and custom buffs can be added by name.
- **Removed** - The old Leveling Bar (Comfort > Leveling) is replaced by the edge XP bar. Its settings are dropped once.

#### Animations

- **New** - Window: pages glide in, the window slides in from its docked edge, the "Applied" toast pops, and Home tiles shine on hover. One switch on Home turns them off.
- **New** - Unit frames: a red damage trail drains behind the health bar after a hit (eased by the client, works with hidden health values).
- **New** - Player frame: breathes red under a low-health threshold (30 % by default, adjustable).
- **New** - Castbars: the bar shakes when a cast is interrupted, with a test button.
- **New** - Camp HUD: animated flames drawn for TomoModForever (16-frame sprite sheet).
- **New** - XP bar: on level up a golden light runs along the bar, the level number pops, the badge flashes and "Level N!" rises in the middle of the screen, with a test button.
- **New** - Missing buffs: icons nudge every few seconds with a red halo. Only textures are animated, never the secure buttons, so it is combat-safe.
- **Fixed** - The level-up animation no longer tears the badge border into long golden lines.

#### Release Notes And Version Metadata

- **Changed** - Every `.toc` declares version 1.1.0.
- **New** - The What's New popup has a 1.1.0 entry, translated into all six languages (enUS, frFR, deDE, esES, itIT, ptBR). The names of the three new modules are translated into the same six languages.

## ####################################

## CHANGELOG 1.0.1

#### Minimap

- **Changed** - The day/night cycle dial that Blizzard draws around the minimap (`UI-HUD-Minimap-DayCycle`) is now hidden when the TomoModForever minimap is enabled.
- **Changed** - The native zone name above the minimap (`MinimapCluster.ZoneTextButton`) and its header background (`MinimapCluster.BorderTop`) are now hidden. The zone is still shown by the TomoModForever info panel.
- **Fixed** - The zone text stayed visible because the info panel only looked for the old `MinimapZoneTextButton` name, which the current client no longer uses.
- **Fixed** - These elements stay hidden after loading screens and zone changes, even when Blizzard tries to show them again. They no longer react to the mouse.

#### Player Power Bar

- **New** - AstralForge: a "Show power on the player frame" checkbox in the player's Display section switches between the power bar in the player frame and the centered resource bar.
- **Fixed** - Characters without a specialization (low level) had no power bar at all: the centered resource bar was never built without a spec, and the player frame skipped its own bar because the centered one was expected. The centered primary power bar is now built without a spec (class power such as Holy Power still waits for one).
- **Fixed** - The player frame no longer hides its power bar for the centered one when the Resource Bars module is disabled.
- **Fixed** - The player frame power bar (mana, energy, rage) did not update when power was spent or regenerated, while the same bar on the target frame did. The unit frames now refresh the power bar on their own power events (`UNIT_POWER_UPDATE`, `UNIT_POWER_FREQUENT`, `UNIT_MAXPOWER`, `UNIT_DISPLAYPOWER`) instead of relying only on oUF.
- **Fixed** - Turning the power bar on or off (AstralForge checkbox, power height between 0 and above, or the "Centered primary power" option in ResourceCastStudio) now applies immediately instead of requiring a `/reload`. ResourceCastStudio was calling a `RebuildUnit` function that did not exist. The change is skipped in combat, where the frame is protected.
- **Fixed** - The player frame no longer keeps an empty gap where the power bar would be when power is shown on the centered bar.

#### Release Notes And Version Metadata

- **Changed** - Every `.toc` declares version 1.0.1.
- **New** - The What's New popup has a 1.0.1 entry, translated into all six languages (enUS, frFR, deDE, esES, itIT, ptBR). The new AstralForge checkbox is translated into the same six languages.

## ####################################

## CHANGELOG 1.0.0

#### TomoModForever — First Release

- **New** - TomoModForever is a streamlined edition of TomoMod built for WoW: Forever. It installs as its own addon (`TomoModForever`) with its own sub-addons (`TomoModForever_Options`, `TomoModForever_AstralForge`, `TomoModForever_CDStudio`, `TomoModForever_GroupStudio`, `TomoModForever_ResourceCastStudio`).
- **Changed** - Settings live in their own saved variables (`TomoModForeverDB`, `TomoModForeverCharDB`, `TomoModForeverDamageMeterDB`, `TomoModForeverCompanionDB`), so the addon starts from clean defaults and never touches a TomoMod profile. Do not enable TomoMod and TomoModForever at the same time.

#### Removed Modules

- **Removed** - Mythic+: the Mythic+ Studio sub-addon, tracker, TomoScore scoreboard, keystone sharing and roulette, teleport menu and the InfoPanel keystone shortcut.
- **Removed** - Interface: the owned action bars, extra-button movers and totem bar.
- **Removed** - Housing (editor clock).
- **Removed** - Comfort: auction recipe tracker, tooltip IDs, class reminder, prey tracker, compass, consumable tracker, gear advisor (and the bag upgrade marker), loot browser (and its chat sidebar button), profession helper, character skin, skyriding and world quests.
- **Changed** - Their options pages, slash commands (`/tm key`, `/tm score`, `/tm loot`, `/tm compass`, `/tm mhub`, `/tm skyride`, `/tm prof`), Layout-mode movers, installer and preset entries, module manifest entries and defaults were removed with them.

#### Forever Palette

- **New** - The interface adopts a WoW: Forever palette: aged bronze for borders and ornaments, antique gold for frames, golden yellow for titles and off-white for text.

#### Release Notes And Version Metadata

- **Changed** - Every `.toc` declares version 1.0.0 and interface 16001. The What's New history starts over at 1.0.0.

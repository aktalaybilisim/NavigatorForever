<p align="center"><img src="media/NavigatorForever_logo-400.png" width="220" alt="Navigator Forever"></p>

# Navigator Forever

Version 0.7.1 · WoW Forever (1.60.1) & Classic Era (1.15.9) · [Türkçe README & Kullanım Rehberi](README.tr.md)

Called **Map Forever** up to 0.2.3. Another CurseForge addon already uses that name, so from 0.3.0 the folder is `NavigatorForever` and the command is `/nf`.

**Navigator Forever** is an all-in-one World Map, Minimap, Quest, Exploration, and Profession companion styled in WoW Forever's native Camelot bronze aesthetic. It runs on both **WoW Forever (1.60.1, Interface `16001`)** and **WoW Classic Era (1.15.9, Interface `11509`)** from a single `.toc`, automatically adapting defaults so it never duplicates features Blizzard already includes on WoW Forever.

**It takes the road, not the mountain:** its 3D arrow, the World Map and the Minimap lead you along the real roads, valleys, bridges and tunnels of both continents and Zephras Isle, with a road network of its own.

<p align="center"><img src="media/gallery/16_roads.jpg" width="860" alt="The way follows the road around the hills"></p>

<p align="center"><img src="media/shot_navigation.png" alt="Quest detail with Guide to Starter, the 3D compass and Blizzard's map pin"></p>

---

## Key Features

### 1. Native 4-Tab Right-Docked Panel (`Quests` / `Explore` / `Profs` / `Settings`)
- Built directly with Blizzard's QuestLog atlases (`QuestLog-main-background`, `questlog-frame`, `SearchBoxTemplate`, `MinimalScrollBar`, `questlog-icon-ticksquare`, `questlog-icon-setting`) and dynamically inherits the client's live `GameFontNormal` / FlareUI font.
- **Auto-Opens with World Map (`M`)** on WoW Forever (`openPanelWithMap = true`, toggleable in Settings), docking flush over `WorldMapFrame.QuestLog` with 0% map obstruction.
- **Locked to Blizzard's Collapse/Expand (`[<?]` / `[>?]`) & Maximize/Minimize:** Collapsing the right pane or maximizing the map cleanly hides Navigator Forever in lockstep; expanding restores it flush inside `WorldMapFrame`.
- **Navigator Forever button** (round compass button on the map's left edge): switches between Navigator Forever's panel and Blizzard's original Quest Log.
- **Pixel-Matched Top Bar:** Full-width live search box, clickable **`Quests: 40/40`** Quest Log total capsule (click or press `Esc` anytime to switch to Blizzard's native Quest Log), and the native Settings gear button.

<p align="center"><img src="media/shot_blizzard_questlog.png" alt="The Navigator Forever button switches back to Blizzard's original Quest Log"></p>

### 2. Quests Tab: Your Quest Log, and What Is Left in This Zone
- **It looks like the game's own Quest Log:** the same bars to fold and unfold, each quest with its level and name, and under it only what is left to do (`- 0/4 Thick Leather`). Behind the name stands the game's own tag, `(Elite)`, `(Dungeon)`, `(Raid)` or `(PvP)`; an elite quest also has a `+` in its level (`[46+]`). A quest whose objectives are done says where to bring it.
- **The map puts it in order:** the headers of your log with something to do on the map you look at stand open on top. The rest of your log is folded below a line, one click away.
- **`Available Quests (21)` and `Not Yet Available (16)`** follow the quests you have: what you can pick up in the zone, and what opens later, with the quest that comes first under its name. The quests of a dungeon with its entrance in the zone are among them, with the dungeon's name. Only quests your character can do are listed. A click opens or folds a bar, and these two stay the way you left them. Where you have no quest of your own, `Available Quests` is open from the start.
- **The quests to pick up need [Questie](https://www.curseforge.com/wow/addons/questie)** (read at runtime; no Questie code or data is bundled). Without it the tab lists your Quest Log. Everything else in Navigator Forever works without it.
- **Inside a dungeon or raid** the map opens on that instance's quests instead of an empty `Azeroth`: the ones you have, then `Available: Maraudon (1)`.
- **`Dungeons` companion link (`Dungeon Book Forever`):** clicking the `Dungeons` tab (or typing `/nf dungeon <name>`) opens our standalone companion addon **Dungeon Book Forever** directly when installed — combining its 37-instance visual Cards Gallery, Bosses & Loot, Trash Drops, Quest Chains, and Floating Compact Tracker with Navigator Forever's 3D Navigation Arrow, road routing, Quest Focus, and in-panel Quest Details (`NavigatorForeverAPI`). Without it installed, the `Dungeons` tab displays a compact companion card pointing to it.
- **Crafting, professions, classes, dungeons and raids** have the headers your Quest Log gives them, on every map. Point at a dungeon's header for its levels and entrance; a right-click on a header opens the map of its zone.
- **On the continent maps** your whole log is listed, folded, and under it `Zones of Kalimdor`: each zone with how many of its quests you have done (`12/45`) and a `?` where you have a quest to work on, golden when one is ready to turn in. Point at a zone for its quests, click it to open its map.
- **Active quests from other zones:** a quest filed under another zone in your Quest Log is listed on the map where its live objective or turn-in is too (`Testing the Vessel` from Feralas while you look at The Hinterlands), under its own header. It counts as active work on the continent maps and leaves the top once its work is elsewhere; the zone's own quest total stays its own.
- **Quest timers:** a timed quest counts down in its row (`Time Left: 34:30`), and its tooltip says `Time left: 34 min 30 sec`. Running quest timers are also shown with the map closed, in a small `Quest Timers` window in WoW Forever's own frame art: per timed quest its name over a bar drawn like the game's breath bar, emptying as the time runs out, with `Time Left: 34:30` under it. The bar is blue, green once the quest is complete and red in its last minute. Drag the window to move it; the button at its top right shrinks it to its title row with the time left, and brings it back. `Show Quest Timers on Screen` in Settings turns it off and `Reset` puts it back under the navigation arrow. The window stays under the minimap's own menus. `/nf timer` tries it all without a timed quest: made-up timers of 1:30 and 45:00 on the first two quests of your Quest Log.
- **How far you are in the zone:** point at `Available Quests` for the quests done there (`1/39`). The bar under the map and the `Explore` tab show the rest: levels, fishing skill and exploration (`3/20 (15%)`).
- **Search:** by the name of a quest, a header, the quest that comes first, or a level; the bars open on what is found.
- **Hide low-level quests** in Settings leaves out the gray quests to pick up, by WoW's own cutoff (`GetQuestGreenRange()`), never a quest in your Quest Log. The bar's tooltip says how many it left out.
- **In-panel Quest Details** for quests you haven't picked up: level and minimum level, prerequisite status, a short quest summary, rewards (XP, money, reputation), quest giver and turn-in NPC with coordinates, and the quest chain (`Pre:` / `Next:` lines marked `Done`, `Active` or `Missing`; click one to open it, `< Back` to return).
- **One-click navigation:** `Start Navigation`, `Guide to Starter` (when the chain's first quest is still missing) and `Guide to Turn-in` point the 3D Navigation Arrow straight at the NPC.
- **Two-way Quest Focus, Questie Tracker menu & Camelot Quest Action Menu:**
  - Click the round mark in front of a quest you have (or `Shift+Left-click`) to focus/unfocus in two-way sync with **Questie Tracker** and WoW's Super Tracking. Selecting or focusing a quest from Questie Tracker automatically switches to `Quests`, clears blocking search text, opens the header it stands under, highlights it, and scrolls straight to it. The header of your focused quest is open on every map.
  - Right-clicking any quest in **Questie Tracker** adds `Navigator Forever: 3D Arrow`, `Navigator Forever: Show in Panel`, and per-objective `Navigator Forever: 3D Arrow` inside `Objectives >`.
  - **Right-click** any quest row in the Quests tab to open the **Camelot Quest Action Menu** (no `Ctrl` needed, no extra row button), with `Point 3D Arrow` (and per-objective 3D Arrow shortcuts), Focus/Unfocus, Show on Map, Quest Details, Show the Game's Quest Log, Share Quest, and Abandon Quest (with Blizzard's confirmation popup).
- **Zero-freeze World & Continent Map performance:** lightweight cached zone quest counts, progressive time-budgeted continent list loading, Quest-Log-first special category scans, and smart `QUEST_LOG_UPDATE` cache preservation keep opening the World Map and switching between continents instantaneous.
- **Smart clicks:**
  - **Left-click any quest** → Navigator Forever's in-panel Quest Details (with live 3D NPC portraits for quest giver and turn-in NPC). A quest you have also shows its progress, its text from your Quest Log and its item rewards, and `Start Navigation` leads to what it asks for or to its turn-in. On Classic Era a quest you have opens in the game's own Quest Log.
  - **Right-click any quest row** → opens the Camelot Quest Action Menu (`Point 3D Arrow`, per-objective 3D arrow, Focus, Show on Map, Details, Show the Game's Quest Log, Share, Abandon).
  - **Round mark / `Shift+Left-click` (active quest)** → toggles two-way Quest Focus with Questie Tracker.
  - **`Shift+Left-click` while typing in chat (any quest row)** → links the quest in chat, as in the game's own Quest Log.
- **`3D Navigate` button** next to `< Back` on Blizzard's Quest Details page (and on Classic Era's `QuestLogFrame`) that points the compass at the selected quest's objective or turn-in NPC.

<p align="center"><img src="media/shot_quests.png" alt="Quests tab with the player's quests for the map, and the Zone Info Plaque"></p>

<p align="center"><img src="media/gallery/04_detail.jpg" width="860" alt="A quest's details, and the way to its giver on the map of Azshara"></p>

<p align="center"><img src="media/shot_quest_detail.png" width="49%" alt="In-panel quest detail with summary, rewards and chain"> <img src="media/shot_chains.png" width="49%" alt="Quests that open later and what they require"></p>

<p align="center"><img src="media/shot_quest_timers.png" alt="Quest Timers window: a bar per timed quest in WoW Forever's own timer-bar art, with the time left under it"></p>

### 3. Taint-Free World Map Right-Click & Shift-Click Navigation
- Uses Blizzard's official `AddCanvasClickHandler` and `AddGlobalPinMouseActionHandler`:
  - **Right-click** (or **Shift-click**) a Blizzard Quest Turn-in (`?`), Active Objective (`...`), Blue Quest Objective Area Blob (`QuestBlobPinTemplate`), **Questie map icon** (Right-click), or native Blizzard POI to point the 3D Navigation Arrow there **without zooming out of the zone**. Right-clicking empty map terrain still zooms out normally.
  - **No automatic Blizzard Map Pin clutter:** Navigator Forever drives its own 3D Navigation Arrow (or TomTom when chosen) cleanly without dropping Blizzard's yellow/blue Map Pin on top of map icons.
  - **Questie's map icons** keep their own Shift-click (Questie hides a quest with it) and **Right-click** points Navigator Forever's 3D arrow there. With the chat input open, Shift-click links the quest in chat as usual.
  - **Dungeon Journal:** on WoW Forever, when the Dungeon Journal addon is loaded, Shift-clicking a dungeon entrance opens that dungeon's page in Dungeon Journal (Right-click or raid entrances still point the 3D arrow). Neither Forever nor Classic Era has dungeon maps of its own, so Navigator Forever cannot open one itself.
  - **Manual Blizzard map pin:** if you manually place a Blizzard map pin with Ctrl+Click, the 3D arrow can still follow it and clear both on arrival (`USER_WAYPOINT_UPDATED`).

### 4. Exploration Discovery Points & Authentic Fog of War
- Official DB2-verified subzone discovery coordinates for **all 45 WoW Forever zones** (including **Zephras Isle**, **Riverglades**, **Shen'dralas**, and **Mount Hyjal**) and **all 41 Classic Era zones**.
- **4 Selectable Custom Discovery Icon Styles** (switchable live in Settings or via `/nf icon`, zero `/reload` needed): **Compass** (blue-gold Logo Medallion, default — `DiscoveryPin.tga`), **Spyglass** (antique bronze — `DiscoverySpyglass.tga`), **Cyan** star, and **Gold** star (`DiscoveryStar.tga`), layered in the exact frame-level sweet spot (above map art & Questie, below player arrow & party dots).
- **Authentic Fog of War Preserved by Default:** Keeps Blizzard's Fog of War intact (`revealFog = false`); hovering any discovery pin (and persistently for the active discovery target) draws a **pure flat alpha-masked translucent blue/emerald silhouette** (`WHITE8X8` + `MaskTexture`) so zero hidden terrain is spoiled. Optional full Fog of War reveal + 5 tint presets (`Blue`, `Sepia`, `Dark`, `Gold`, `None`) remain available in Settings.
- **Auto-Next Explorer Tour:** Automatically guides you to the nearest remaining unexplored subzone each time you uncover an area.
- **Quick Toggle on the Zone Info Plaque:** **Left-click** the discovery icon & progress (`16/26 (62%)`) on the plaque under the map to toggle discovery pins on or off instantly without opening Settings (the icon dims while hidden; no right-click needed).

<p align="center"><img src="media/shot_discovery_toggle.png" alt="Quick show/hide discovery pins directly on the Zone Info Plaque"></p>

### 5. Profs Tab: Where to Train Past 150 and 225
- **35 verified NPCs for all 9 professions** (Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring, Cooking, Fishing, First Aid), Alliance, Horde and neutral, with coordinates:
  - **Expert (125–225):** book vendors and Expert trainers (e.g. *Kitta Firewind* and *Hgarth* for Enchanting)
  - **Artisan (225–300):** Artisan trainers and Artisan quests
  - **Specializations:** quest givers and trainers for Armorsmith, Weaponsmith, Gnomish and Goblin Engineering, and Dragonscale, Elemental and Tribal Leatherworking
- **Your professions or all of them:** `My Profs` (the default, `onlyMyProfessions = true`) lists only the professions your character has, with your live rank (`Cooking 225/225`); `150 Book`, `225+ Quest` and `All` cover every profession, so you can also plan one you haven't learned yet. Switching between `My Profs` and `All` updates the World Map and Minimap pins right away.
- **Learned-profession detection** on both clients (`GetProfessions` / `C_SkillInfo` on WoW Forever, `GetSkillLineInfo` on Classic Era).
- **`/nf prof`** opens the tab; search by NPC, profession or zone, and click a row to open that map and point the 3D compass at the NPC.

<p align="center"><img src="media/shot_profs_all.png" width="49%" alt="Profs tab, All: every profession's trainers, quests and book vendors"> <img src="media/shot_profs_mine.png" width="49%" alt="Profs tab, My Profs: the ones for your own professions"></p>

### 6. Minimap Pin Mirroring
- Renders all enabled Navigator Forever World Map pins directly onto the **Minimap** (`NavigatorForeverMinimapOverlay`): Profession Trainers / Book Vendors / Spec Quest NPCs (with matching circular icon + `!`/Book corner badge), Discovery Points, Dungeons (when enabled), and Classic Era Flight Masters / custom waypoints.
- Supports live `C_Minimap.GetViewRadius()` scaling (plus Classic Era indoor/outdoor zoom fallback), both **Square (FlareUI)** and **Round** minimap shapes (`GetMinimapShape()`), rotating minimaps, hover tooltips, click-to-navigate, and a Settings toggle (`showMinimapPins = true`).
- **Right-click to go there (`minimapRightClickNav = true`):** a right-click on any spot of the Minimap points the 3D arrow at it, and on a Questie Minimap icon at that quest (again to clear it). Left-click still pings.
- **The same clicks as on the World Map:** Left-click sets the 3D arrow and clears it on the active pin; `Shift+Left-click` on a discovery pin guides to the nearest undiscovered point. The pins sit above click layers other addons put on the Minimap (FlareUI's square minimap) and below minimap button drawers and menus.

### 7. True-3D Navigation Arrow HUD (9 Styles), Arrival Auto-Clear & Corpse Tracking
- **8 True-3D Perspective Sprite-Sheet Arrow Styles + Classic Compass Ring** (switchable live in Settings or via `/nf style`, zero `/reload` needed): **Crest 3D** *(default)*, **Gold 3D**, **Spear 3D**, **Chevron 3D**, **Crystal 3D**, **Obsidian**, **Frost 3D**, **Drake 3D** (each rendered as an 88-angle true-3D beveled sprite sheet with a recessed core that shifts dynamically from Emerald ahead → Amber Gold angled → Ruby Red behind), plus the hand-painted **Compass** ring (`CompassRing.tga` + `Arrow.tga` + `ArrowGem.tga`). Displays crisp metric/yard distance and live speed-based ETA.
- **Auto-Clear on Arrival (`autoClearOnArrival = true`):** Reaching within ~18 yards of a normal destination automatically clears the 3D Navigation Arrow (includes a near-start guard so clicking a nearby NPC never insta-clears, while preserving discovery & corpse behavior).
- **Combat Auto-Hide & Secret-Value Safety (`hideHudInCombat = true`):** Hides the 3D Navigation HUD cleanly during combat and restores it immediately afterward without clearing your target; all `OnUpdate` and unit/map reads guard WoW Forever 12.x engine secret values (`issecretvalue`).
- **Moved and sized in the game's Edit Mode** (`Esc` > `Edit Mode`): the arrow and the Quest Timers window each have a box of their own there, with a place for each layout, magnets (the grid, the middle and edges of the screen, the other frames), a size from `50%` to `150%` and `When to show` (the arrow: always or out of a fight; the timers: also outside dungeons and raids). The timers window has an alignment too: the edge that stays put when it is minimized. With nothing to show, an example stands in the box. Alt + drag on the arrow and dragging the window still work.
- **Automatic Corpse Tracking (`trackCorpse = true`):** Automatically points a crimson arrow to your corpse on death (with cross-zone continent bearing fallback) and restores your previous waypoint upon resurrection.
- **Travel advice for far targets (`travelAdvice = true`):** for a target far away or on the other continent the compass points to the first step of the quickest way (a flight master of your side, the zeppelin tower or boat dock, or your Hearthstone or a Mage teleport) and names it (`Flight: Orgrimmar > Gadgetzan`); the steps still ahead stand in a row below (`Flight > Boat > Flight`). The route is told once in chat and drawn on the World Map as a row of dots, with the game's own art at its stops: the flight master, the goblin zeppelin of the game's credits, the ship of your side (an Alliance galleon or a Horde dreadnaught) and the Hearthstone. Flights are advised only between flight masters this character has opened: it learns them when you talk to a flight master (once on each continent) and when you discover a new flight path. When the flight master near the target is still closed, the way ends with `Go to the zone: Felwood`, and the arrow takes you there.
- **The way on foot follows the roads:** what you walk or ride is drawn along the real roads, valleys, bridges and tunnels, not as a straight line over the mountains. The arrow points a little ahead on the road, and the distance and time are the ones along it. The Minimap shows the same gold dots around you, standing still on the ground while you walk along them. The road network is our own, made from the terrain of the game itself, one for WoW Forever (with Zephras Isle) and one for Classic Era. Close to the target, and to your corpse, the arrow points straight.
- **Through the capitals by their streets:** inside Orgrimmar, Thunder Bluff, Undercity, Stormwind City, Ironforge and Darnassus the way follows the streets, bridges, ramps and tunnels up to the target; from outside it leads in through the gate.
- **Flight times (`showFlightTimes = true`):** on the flight map, a place you can fly to shows the estimated time under its price, with the stops on the way (`Est. flight: ~6m 37s (1 stop)`). After your first flight there, it shows the time that flight took. The estimates are our own, from the length of the flight paths in the game's files.
- **Hidden passes and tunnels (`showHiddenPasses = false`):** 58 passes and tunnels (48 on Classic Era), nearly all of them not drawn on the World Map, have a pin on the zone's map, the continent's map and the Minimap that says what they link: the sewers of Undercity, the tunnels of Darkwhisper Gorge, the path into Twilight Grove. Chat names the hidden pass your way goes through. The pins are hidden at first: the cave icon on the plaque under the map shows and hides them all with one click.
- **Zone entrances (`showZoneEntrances = true`):** a green arrow on the zone's map marks each road, gate, bridge and lift into the next zone (54 crossings, 47 on Classic Era) and shows where it leads and the levels there.
- **The dungeon's own map (`showDungeonMap = true`):** inside 25 old dungeons and raids the World Map opens on Blizzard's drawing of the place, on the floor you stand on (68 floors; Scholomance on WoW Forever only). The arrows or the mouse wheel turn to the other floors, `World Map` or a right-click shows the world. When FlareUI, Leatrix Maps or the Forever Dungeon Journal shows a dungeon map of its own, that one stays.
- **Bosses on it (`showBossPins = true`):** 224 bosses have a mark in their place, also on FlareUI's dungeon map; one who can be in one of several places has a fainter mark on each of them ("May be here"). With **Dungeon Book Forever** the mark is the boss's own face, pointing at it shows its level too, and a boss killed in this run goes grey under a red X. A click on the mark opens what the boss drops in a window beside it (an older Dungeon Book Forever opens the dungeon's page).
- **Your room on it (`showDungeonRoom = true`):** a golden ring around the room you are in, also on FlareUI's dungeon map; in a passage without a name the last room stays, faint. The game gives no exact place inside a dungeon, only the room's name: 157 rooms in 18 dungeons and raids, English names (Dire Maul on Classic Era only).
- **TomTom:** when TomTom is loaded, Navigator Forever asks once whether its own 3D compass or TomTom's arrow should show the way. With TomTom, every target (quests, discovery points, professions, dungeons, flights, map Shift-click, `/nf way`, corpse) becomes one TomTom waypoint and the compass stays hidden. Change it in Settings (`Use TomTom Arrow Instead of Compass`) or with `/nf arrow`.

<p align="center"><img src="media/gallery/18_minimap.jpg" width="860" alt="The same way on the World Map and on the Minimap"></p>

<p align="center"><img src="media/gallery/20_flights.jpg" width="860" alt="The flight map with the estimated flight time under the price"></p>

<p align="center"><img src="media/gallery/21_entrances.jpg" width="860" alt="Orgrimmar with a green arrow at its main gate"></p>

<p align="center"><img src="media/gallery/22_passes.gif" width="860" alt="A click on the small cave of the info bar shows Kalimdor's passes and tunnels"></p>

<p align="center"><img src="media/gallery/17_targets.gif" width="860" alt="A click on a place on the map: the dots and the 3D arrow lead there along the road"></p>

<p align="center"><img src="media/shot_corpse_3d.png" alt="Live in-game true-3D navigation arrow pointing to your corpse with distance and ETA"> <img src="media/arrows_3d_showcase.png" width="440" alt="All 8 true-3D perspective navigation arrow styles across 5 angles"></p>

### 8. Zone Info Plaque & World Data
- Hand-painted 3-slice antique-bronze **Zone Info Plaque** (`InfoBar.tga`) in the middle under the map (inside its bottom edge when the big map fills the screen), showing:
  - Level-colored **Quest Level Range** (with Alliance/Horde skews)
  - Live-colored **Fishing Skill Requirement** (minimum & 100% no-getaway + subzone caveats)
  - Per-zone **Quest Progress** (`completed/total`)
  - Per-zone **Exploration Progress** (`explored/total (%)`)
  - Live **Continent Hover** readout when moving the cursor across Kalimdor / Eastern Kingdoms / Azeroth.
- Its place is fixed; **resize it (`70%–140%`)** in Settings or reset via `/nf reset`.
- Includes all **9 new WoW Forever 1.60.1 dungeons** (auto-deduplicated against Blizzard's native `DungeonEntrancePinTemplate` and `C_EncounterJournal`) plus Classic Era Flight Masters and Coordinates bar.
- **The map's window (`moveMap = true`):** drag the World Map by its title bar to any place on the screen; it opens there again. While you move the map is see-through, as far as you set it (`10%–95%`), and opaque with the mouse on it. The large map keeps its place, and so does a map that another addon already moves.

### 9. Settings Tab: Turn Every Feature On or Off
Everything above can be switched on or off in the **Settings** tab (gear button or `/nf settings`), which has its own search box:
- **Exploration & Fog of War:** discovery pins, 4 discovery icon styles (`Compass`, `Spyglass`, `Cyan`, `Gold`), also show explored points, highlight area on hover, Auto-Next Explorer Tour, reveal unexplored fog, tint unexplored areas (`Blue`, `Sepia`, `Dark`, `Gold`, `None`).
- **Map & Compass:** open the panel with the World Map, hide low-level quests, Zone Info Plaque, profession NPCs, only my learned professions, opposite-faction profession NPCs, Minimap pins, the Minimap button, dungeon & raid entrances, 3D Navigation HUD + 9 selectable arrow styles (8 true-3D + Compass), use TomTom arrow instead of compass (when TomTom is loaded), hide it in combat, auto-clear on arrival, directions (roads, flights, Hearthstone, boats), flight times on the flight map, Right-click / Shift-click map navigation, Right-click Minimap navigation, hidden passes, zone entrances, the dungeon's map with its bosses and your room, corpse tracking.
- **Appearance & Tools:** map scale and Zone Info Plaque size (`70%–140%`) with reset, moving the map by its title bar, fading it while you move and its opacity then, language (`EN / TR`), real Turkish letters or ASCII, and a status report in chat.

<p align="center"><img src="media/shot_settings.png" width="74%" alt="Settings tab"> <img src="media/shot_settings_2.png" width="22%" alt="Settings tab, compass and appearance options"></p>

---

## Quick Usage Guide

### Mouse Controls
| Where | Action | Result |
|---|---|---|
| **World Map (`M`)** | Open map | Navigator Forever panel opens automatically docked on the right (WoW Forever) |
| **Top `Quests: 40/40` box** | Left-click (or `Esc`) | Switch cleanly to Blizzard's native Quest Log |
| **Blizzard `[<?]` / `[>?]`** | Click | Collapses / expands both Quest Log & Navigator Forever in lockstep |
| **Navigator Forever map button** | Left-click / Shift+Click | Switch between Navigator Forever and Blizzard's original Quest Log / Guide to nearest discovery point |
| **Header in the Quests tab** | Left-click / Right-click | Open or fold it / Open the map of its zone |
| **Quest row (Active)** | Left-click / Right-click / Round mark (`Shift+Click`) | Open in-panel Quest Details (Classic Era: the game's Quest Log) / Open Camelot Quest Action Menu / Toggle Quest Focus |
| **Any quest row, while typing in chat** | Shift+Left-click | Link the quest in chat |
| **Quest row (Available/Locked)** | Left-click / Right-click | Open native in-panel Quest Details (with 3D NPC portraits) / Open Camelot Quest Action Menu |
| **Questie Tracker quest** | Right-click | `Navigator Forever: 3D Arrow`, `Show in Panel`, and per-objective `3D Arrow` under `Objectives >` |
| **World Map quest / Questie icon / blob / POI** | Right-click (or Shift-click) | Point 3D Navigation Arrow without zooming out (empty map right-click still zooms out) |
| **Discovery pin (World Map)** | Left-click / Shift+Click | Set or clear 3D arrow / Guide to nearest unexplored point |
| **Profession / Dungeon / Flight pin** | Left-click | Point 3D Navigation Arrow |
| **Dungeon entrance, with Dungeon Journal loaded (Forever)** | Shift-click | Open that dungeon's page in Dungeon Journal |
| **Minimap, any spot or Questie icon** | Right-click | Point 3D Navigation Arrow there (again on the icon: clear it) |
| **3D Compass HUD** | Left-click / Shift+Click / Right-click / Alt+Drag | Open target map / Nearest discovery / Clear waypoint / Move HUD |
| **Arrow and Quest Timers, in Edit Mode** | Drag the box / Click it | Move with magnets, a place for each layout / Size, when to show (timers: alignment too), settings |
| **Minimap button** | Left-click / Right-click / Shift+Left-click / Drag | Open the map and the panel / Nearest discovery / Hide the button / Move it around the Minimap |
| **Zone Info Plaque** | Left-click / Shift+Click | Toggle panel / Nearest discovery |
| **Zone entrance (green arrow)** | Left-click / Right-click | Set or clear 3D arrow / Open the next zone's map |
| **Hidden pass** | Left-click | Set or clear 3D arrow (on a continent map: left-click opens its zone, right-click sets the arrow) |
| **Plaque Discovery icon (`16/26`)** | Left-click | Toggle discovery points on / off (dims when hidden) |
| **Plaque cave icon (`29`)** | Left-click | Show or hide the passes and tunnels on the map and the Minimap (dims when hidden) |

### Slash Commands
| Command | Alias (TR) | Action |
|---|---|---|
| `/nf` or `/navigatorforever` | — | Open World Map and toggle the Navigator Forever panel |
| `/nf quests` | `/nf gorev` | Open the **Quests** tab directly |
| `/nf dungeon [name]` | `/nf zindan` | Open companion **Dungeon Book Forever** (if installed) or show companion info |
| `/nf prof` | `/nf meslek` | Open the **Professions (150/225+)** tab directly |
| `/nf settings` | `/nf ayar` | Open the **Settings** tab directly |
| `/nf next` | `/nf siradaki` | Guide to the nearest unexplored discovery point |
| `/nf tour` | `/nf tur` | Toggle Auto-Next Explorer Tour mode |
| `/nf status` | `/nf durum` | Print current zone exploration % and quest progress in chat |
| `/nf fog` | `/nf sis` | Toggle optional Fog of War reveal |
| `/nf pins` | `/nf nokta` | Toggle discovery pins |
| `/nf minimap` | — | Show or hide the Minimap button |
| `/nf icon [name]` | `/nf ikon` | Cycle or pick discovery icon (`compass`, `spyglass`, `cyan`, `gold`) |
| `/nf style [name]` | `/nf stil` | Cycle or pick 3D navigation arrow style (`gold`, `spear`, `chevron`, `crystal`, `obsidian`, `crest`, `frost`, `drake`, `compass`) |
| `/nf way X Y [label]` | `/nf yol` | Set a custom waypoint (`/way` also works if TomTom is not installed) |
| `/nf clear` | `/nf temizle` | Clear the active waypoint and Blizzard map pin |
| `/nf arrow compass\|tomtom` | `/nf ok pusula\|tomtom` | Show the way with the Navigator compass or TomTom's arrow (TomTom must be loaded) |
| `/nf lang tr\|en` | `/nf dil` | Switch between Turkish and English |
| `/nf letters` | `/nf harf` | Toggle real Turkish letters (`ş ğ ı`) vs font-safe ASCII fallback (`s g i`) |
| `/nf timer` | `/nf sure` | Timer test: made-up quest timers (1:30 and 45:00) on the first two quests of your Quest Log, to see the countdown and the timer window without a timed quest; run it again to stop |
| `/nf reset` | `/nf sifirla` | Reset map scale, Zone Info Plaque size, the sizes of the arrow and Quest Timers, and the positions of the World Map, the arrow and Quest Timers (in every Edit Mode layout) |

---

## Installation

1. Download the latest `NavigatorForever-0.7.1.zip` release (or install via CurseForge).
2. Extract the `NavigatorForever` folder into your client's `Interface\AddOns\` directory:
   - WoW Forever: `...\World of Warcraft\_forever_\Interface\AddOns\NavigatorForever`
   - WoW Classic Era: `...\World of Warcraft\_classic_era_\Interface\AddOns\NavigatorForever`
3. Restart the game or run `/reload`.
4. Optional: install [Questie](https://www.curseforge.com/wow/addons/questie) for the **Quests** tab, and our companion addon **Dungeon Book Forever** for the full visual Dungeon Book, boss/trash loot tables, quest chains, and floating dungeon tracker.

The interface starts in English (Turkish on a Turkish client). Type `/nf dil tr` for Turkish; the choice is saved.

---

## Development, Testing & Packaging

```powershell
# Regenerate NavigatorForever/MapData.lua from official wago.tools DB2 CSVs
python tools\fetch_map_data.py

# Regenerate the dungeon maps and the bosses' places in NavigatorForever/Data.lua, from the same source
python tools\build_dungeon_maps.py

# Regenerate the rooms on them, from the installed Classic Era client (wow.tools.local has to run, see the file)
python tools\build_dungeon_rooms.py

# Run Lua 5.1 syntax check, unit tests, fake-game simulator, and global leak check
cd tools\test
npm install   # first time only
npm test
npm run globals

# Package CurseForge / GitHub release zip (.release/NavigatorForever-0.7.1.zip)
powershell -NoProfile -File tools\package.ps1
```

## Support

Navigator Forever is free. If it helps you, you can support its development on
[Buy Me a Coffee](https://buymeacoffee.com/plusworks).

## License

The boxes in the game's Edit Mode use [LibEditMode](https://github.com/p3lim-wow/LibEditMode) by Adrian L Lange, shipped unmodified in
`NavigatorForever/libs/LibEditMode` under its own license (`LICENSE.txt` there).

All rights reserved: see [LICENSE](LICENSE). Navigator Forever is free to use and its source is open to read, but its code
and its road network may not be copied into other addons or uploaded elsewhere without permission. Versions up to 0.4.1
were published under the MIT License and stay under it.

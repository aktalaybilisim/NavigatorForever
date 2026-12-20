<p align="center"><img src="media/NavigatorForever_logo-400.png" width="220" alt="Navigator Forever"></p>

# Navigator Forever

Version 0.6.4 · WoW Forever (1.60.1) & Classic Era (1.15.9) · [Türkçe README & Kullanım Rehberi](README.tr.md)

Called **Map Forever** up to 0.2.3. Another CurseForge addon already uses that name, so from 0.3.0 the folder is `NavigatorForever` and the command is `/nf`.

**Navigator Forever** is an all-in-one World Map, Minimap, Quest, Exploration, and Profession companion styled in WoW Forever's native Camelot bronze aesthetic. It runs on both **WoW Forever (1.60.1, Interface `16001`)** and **WoW Classic Era (1.15.9, Interface `11509`)** from a single `.toc`, automatically adapting defaults so it never duplicates features Blizzard already includes on WoW Forever.

**It takes the road, not the mountain:** its 3D arrow, the World Map and the Minimap lead you along the real roads, valleys, bridges and tunnels of both continents and Zephras Isle, with a road network of its own.

<p align="center"><img src="media/gallery/16_roads.jpg" width="860" alt="A way that follows the road around the hills"></p>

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

### 2. Quests Tab: What Is Left in This Zone
- **Needs [Questie](https://www.curseforge.com/wow/addons/questie)** (read at runtime; no Questie code or data is bundled). Everything else in Navigator Forever works without it.
- **The current zone's quests you haven't done yet, the ones in your Quest Log, and quest chains** (where each chain starts, and locked quests with the quest they require), each row with level, XP, money and reputation rewards. Only your faction's quests and the ones both factions share are listed. The filters show what is left at a glance: `All`, `Avail (21)`, `Active (1)`, `Chain (16)`. An active quest whose objectives are done says `Complete`; a timed quest shows its time left instead (`Time Left: 34:30`, see Quest timers below), and an elite quest shows `+` in its level (`[46+]`). Hovering a quest you are on lists its objectives with progress (`0/4 Thick Leather (4 left)`); one you have not picked up shows its objective summary. The map opens on `Active`, your quests in that zone; where you have none it opens on `Avail`, and a filter you pick stays until you close the map. The quests of a dungeon whose entrance is in the zone are listed too, after the zone's own quests under a header with the dungeon's name, each with a `D` after the level (`[41] D Key Ingredients` under `Krol'dok Stronghold` in Riverglades) — and while you are **inside a dungeon or raid**, opening the map automatically displays that instance's quests, level range, progress, and entrance zone right in the panel (including active Quest Log entries and cross-zone dungeon objectives) instead of an empty `Azeroth` world view.
- **`Dungeons`: pick a dungeon and see what to do for it.** The last filter lists the dungeons and raids that have quests for your character, by level, with how many are left: those of the continent on the map (or of the zone's continent), and all of them on the world map. A search goes through all of them. Click one to open it: the quests in your Quest Log first with what is left to do, then the ones you can take, then the ones that need something first. Under those stand their pre-quests, numbered in the order you do them, wherever in the world they are (`4 pre-quests left`). Only your own side, race and class. Inside a dungeon its list opens by itself.
- **Who gives them, on the map:** while a dungeon is open there, a yellow `!` with a small dungeon door marks everyone who gives you one of its quests or pre-quests now, on zone and continent maps; a giver inside the dungeon is marked at its entrance. Left-click sets the 3D arrow (on a continent map it opens the zone), Right-click always sets the arrow. Left-click on a row opens the quest's details and moves the map to its giver, marked with a bigger, pulsing `!` (`Start Navigation` sets the arrow); Right-click on a row sets the arrow at once. On a quest you cannot take yet both lead to the first one before it. The other lists mark the giver of the quest whose details are open too.
- **A window of its own for the dungeon you follow:** `Track in its own window`, under an open dungeon, keeps all its remaining quests beside the game, map open or closed: the objectives left, who gives the others, and the pre-quests in their order. Left-click a quest, and the 3D arrow stays with it: giver, objectives, turn-in, then the next pre-quest, until you clear it or point it elsewhere. Right-click opens the quest on the map (or in the Quest Log), `Shift+Left-click` while typing in chat links it. Drag it anywhere, fold it down to its title; the place and the dungeon are kept, the dungeon per character.
- **Collapsible Crafting, Profession & Class categories on every map:** Crafting (`Craftsman's Writ`), Camping, Fishing, Cooking, First Aid, primary profession and your own Class quests appear in Blizzard Quest Log-style collapsible bars (`+` / `-`) on every zone and continent map. Categories with work on the map you are viewing open expanded and highlight `Here`; active quests in other zones stay collapsed (`+`) until expanded, list their target zone right on the row, and right-clicking jumps the World Map straight to that zone and sets the 3D arrow.
- **A header for each dungeon and raid on the continent maps:** on Kalimdor, Eastern Kingdoms and Azeroth, every dungeon or raid you have quests for in your Quest Log has its own collapsible bar (`Maraudon (2)`), the ones with a quest ready to turn in first; the zone rows count only the quests outside dungeons. Hover it for its level range, entrance and quests, Left-click to open or close it, Right-click for the map of the zone with the entrance.
- **Active quests from other zones:** a quest filed under another zone in your Quest Log is listed on the map where its live objective or turn-in is too (`Testing the Vessel` from Feralas while you look at The Hinterlands), with the zone it is filed under on its row and in its tooltip. It counts as active work on the continent maps and leaves the list once its work is elsewhere; the zone's own quest total stays its own.
- **Quest timers:** a timed quest counts down in its row instead of `Active` (`Time Left: 34:30`), and its tooltip says `Time left: 34 min 30 sec`. Running quest timers are also shown with the map closed, in a small `Quest Timers` window in WoW Forever's own frame art: per timed quest its name over a bar drawn like the game's breath bar, emptying as the time runs out, with `Time Left: 34:30` under it. The bar is blue, green once the quest is complete and red in its last minute. Drag the window to move it; the button at its top right shrinks it to its title row with the time left, and brings it back. `Show Quest Timers on Screen` in Settings turns it off and `Reset` puts it back under the navigation arrow. The window stays under the minimap's own menus. `/nf timer` tries it all without a timed quest: made-up timers of 1:30 and 45:00 on the first two quests of your Quest Log.
- **Zone header:** level range, fishing skill (yours against the zone's requirement), quest progress (`1/39 (3%)`) and exploration progress (`3/20 (15%)`).
- **Search & `Hide low-level quests`:** search by name, prerequisite or level; the tick box hides gray quests using WoW's own cutoff (`GetQuestGreenRange()`), never hides quests in your Quest Log, and shows how many it hid.
- **In-panel Quest Details** for quests you haven't picked up: level and minimum level, prerequisite status, a short quest summary, rewards (XP, money, reputation), quest giver and turn-in NPC with coordinates, and the quest chain (`Pre:` / `Next:` lines marked `Done`, `Active` or `Missing`; click one to open it, `< Back` to return).
- **One-click navigation:** `Start Navigation`, `Guide to Starter` (when the chain's first quest is still missing) and `Guide to Turn-in` point the 3D Navigation Arrow straight at the NPC.
- **Two-way Quest Focus, Questie Tracker menu & Camelot Quest Action Menu:**
  - Click the circular focus badge on any active quest row (or `Shift+Left-click`) to focus/unfocus in two-way sync with **Questie Tracker** and WoW's Super Tracking. Selecting or focusing a quest from Questie Tracker automatically switches to `Quests`, clears blocking search text, expands any collapsed category holding it, highlights it, and scrolls straight to it. On other zones or continent maps, your focused quest stays pinned at the top (`Focused quest | <Zone>`).
  - Right-clicking any quest in **Questie Tracker** adds `Navigator Forever: 3D Arrow`, `Navigator Forever: Show in Panel`, and per-objective `Navigator Forever: 3D Arrow` inside `Objectives >`.
  - `Ctrl+Right-click` any quest row to open a taint-free **Camelot Quest Action Menu** on the map side of the panel, with per-objective 3D Arrow shortcuts, Focus/Unfocus, Show on Map, Open in Quest Log, Share Quest, and Abandon Quest (with Blizzard's confirmation popup).
- **Zero-freeze World & Continent Map performance:** lightweight cached zone quest counts, progressive time-budgeted continent list loading, Quest-Log-first special category scans, and smart `QUEST_LOG_UPDATE` cache preservation keep opening the World Map and switching between continents instantaneous.
- **Smart clicks:**
  - **Left-click an active quest** → Blizzard's own Quest Details (`< Back` returns to Navigator Forever's list with filter and scroll kept).
  - **Left-click any other quest** → Navigator Forever's in-panel Quest Details.
  - **Right-click any quest row** → points the 3D compass at the quest giver (or the chain starter if the quest is locked).
  - **Focus badge / `Shift+Left-click` (active quest)** → toggles two-way Quest Focus with Questie Tracker.
  - **`Shift+Left-click` while typing in chat (any quest row)** → links the quest in chat, as in the game's own Quest Log.
  - **`Ctrl+Right-click` (any quest row)** → opens the Camelot Quest Action Menu (per-objective 3D arrow, Focus, Share, Abandon).
- **`3D Navigate` button** next to `< Back` on Blizzard's Quest Details page (and on Classic Era's `QuestLogFrame`) that points the compass at the selected quest's objective or turn-in NPC.

<p align="center"><img src="media/shot_quests.png" alt="Quests tab: zone header, filters with counts and the Zone Info Plaque"></p>

<p align="center"><img src="media/gallery/24_dungeons.jpg" width="860" alt="The Dungeons list: Kalimdor's dungeons, and Blackmaw Hold open with its quests and the ones before them"></p>

<p align="center"><img src="media/gallery/25_givers.jpg" width="860" alt="A quest's giver marked in Azshara, with the way there on the map and the 3D arrow"></p>

<p align="center"><img src="media/gallery/26_tracker.jpg" width="860" alt="The dungeon's own window beside the game: the quests of Blackmaw Hold, the ones before them, and the arrow of the one clicked"></p>

<p align="center"><img src="media/shot_quest_detail.png" width="49%" alt="In-panel quest detail with summary, rewards and chain"> <img src="media/shot_chains.png" width="49%" alt="Chain filter: locked quests and what they require"></p>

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

<p align="center"><img src="media/shot_profs_all.png" width="49%" alt="Profs tab, All: every profession's trainers, quests and book vendors"> <img src="media/shot_profs_225.png" width="49%" alt="Profs tab, 225+ Quest for your own professions"></p>

### 6. Minimap Pin Mirroring
- Renders all enabled Navigator Forever World Map pins directly onto the **Minimap** (`NavigatorForeverMinimapOverlay`): Profession Trainers / Book Vendors / Spec Quest NPCs (with matching circular icon + `!`/Book corner badge), Discovery Points, Dungeons (when enabled), and Classic Era Flight Masters / custom waypoints.
- Supports live `C_Minimap.GetViewRadius()` scaling (plus Classic Era indoor/outdoor zoom fallback), both **Square (FlareUI)** and **Round** minimap shapes (`GetMinimapShape()`), rotating minimaps, hover tooltips, click-to-navigate, and a Settings toggle (`showMinimapPins = true`).
- **Right-click to go there (`minimapRightClickNav = true`):** a right-click on any spot of the Minimap points the 3D arrow at it, and on a Questie Minimap icon at that quest (again to clear it). Left-click still pings.
- **The same clicks as on the World Map:** Left-click sets the 3D arrow and clears it on the active pin; `Shift+Left-click` on a discovery pin guides to the nearest undiscovered point. The pins sit above click layers other addons put on the Minimap (FlareUI's square minimap) and below minimap button drawers and menus.

### 7. True-3D Navigation Arrow HUD (9 Styles), Arrival Auto-Clear & Corpse Tracking
- **8 True-3D Perspective Sprite-Sheet Arrow Styles + Classic Compass Ring** (switchable live in Settings or via `/nf style`, zero `/reload` needed): **Crest 3D** *(default)*, **Gold 3D**, **Spear 3D**, **Chevron 3D**, **Crystal 3D**, **Obsidian**, **Frost 3D**, **Drake 3D** (each rendered as an 88-angle true-3D beveled sprite sheet with a recessed core that shifts dynamically from Emerald ahead → Amber Gold angled → Ruby Red behind), plus the hand-painted **Compass** ring (`CompassRing.tga` + `Arrow.tga` + `ArrowGem.tga`). Displays crisp metric/yard distance and live speed-based ETA.
- **Auto-Clear on Arrival (`autoClearOnArrival = true`):** Reaching within ~18 yards of a normal destination automatically clears the 3D Navigation Arrow (includes a near-start guard so clicking a nearby NPC never insta-clears, while preserving discovery & corpse behavior).
- **Combat Auto-Hide & Secret-Value Safety (`hideHudInCombat = true`):** Hides the 3D Navigation HUD cleanly during combat and restores it immediately afterward without clearing your target; all `OnUpdate` and unit/map reads guard WoW Forever 12.x engine secret values (`issecretvalue`).
- **Automatic Corpse Tracking (`trackCorpse = true`):** Automatically points a crimson arrow to your corpse on death (with cross-zone continent bearing fallback) and restores your previous waypoint upon resurrection.
- **Travel advice for far targets (`travelAdvice = true`):** for a target far away or on the other continent the compass points to the first step of the quickest way (a flight master of your side, the zeppelin tower or boat dock, or your Hearthstone or a Mage teleport) and names it (`Flight: Orgrimmar > Gadgetzan`); the steps still ahead stand in a row below (`Flight > Boat > Flight`). The route is told once in chat and drawn on the World Map as a row of dots, with the game's own art at its stops: the flight master, the goblin zeppelin of the game's credits, the ship of your side (an Alliance galleon or a Horde dreadnaught) and the Hearthstone. Flights are advised only between flight masters this character has opened: it learns them when you talk to a flight master (once on each continent) and when you discover a new flight path. When the flight master near the target is still closed, the way ends with `Go to the zone: Felwood`, and the arrow takes you there.
- **The way on foot follows the roads:** what you walk or ride is drawn along the real roads, valleys, bridges and tunnels, not as a straight line over the mountains. The arrow points a little ahead on the road, and the distance and time are the ones along it. The Minimap shows the same gold dots around you, standing still on the ground while you walk along them. The road network is our own, made from the terrain of the game itself, one for WoW Forever (with Zephras Isle) and one for Classic Era. Close to the target, and to your corpse, the arrow points straight.
- **Through the capitals by their streets:** inside Orgrimmar, Thunder Bluff, Undercity, Stormwind City, Ironforge and Darnassus the way follows the streets, bridges, ramps and tunnels up to the target; from outside it leads in through the gate.
- **Flight times (`showFlightTimes = true`):** on the flight map, a place you can fly to shows the estimated time under its price, with the stops on the way (`Est. flight: ~6m 37s (1 stop)`). After your first flight there, it shows the time that flight took. The estimates are our own, from the length of the flight paths in the game's files.
- **Hidden passes and tunnels (`showHiddenPasses = false`):** 58 passes and tunnels (48 on Classic Era), nearly all of them not drawn on the World Map, have a pin on the zone's map, the continent's map and the Minimap that says what they link: the sewers of Undercity, the tunnels of Darkwhisper Gorge, the path into Twilight Grove. Chat names the hidden pass your way goes through. The pins are hidden at first: the cave icon on the plaque under the map shows and hides them all with one click.
- **Zone entrances (`showZoneEntrances = true`):** a green arrow on the zone's map marks each road, gate, bridge and lift into the next zone (54 crossings, 47 on Classic Era) and shows where it leads and the levels there.
- **TomTom:** when TomTom is loaded, Navigator Forever asks once whether its own 3D compass or TomTom's arrow should show the way. With TomTom, every target (quests, discovery points, professions, dungeons, flights, map Shift-click, `/nf way`, corpse) becomes one TomTom waypoint and the compass stays hidden. Change it in Settings (`Use TomTom Arrow Instead of Compass`) or with `/nf arrow`.

<p align="center"><img src="media/gallery/18_minimap.jpg" width="860" alt="The same way on the World Map and on the Minimap"></p>

<p align="center"><img src="media/gallery/19_cities.jpg" width="860" alt="Through Thunder Bluff, over the bridge to The Elder Rise"></p>

<p align="center"><img src="media/gallery/20_flights.jpg" width="860" alt="The flight map with the estimated flight time under the price"></p>

<p align="center"><img src="media/gallery/21_entrances.jpg" width="860" alt="Orgrimmar with a green arrow at its main gate"></p>

<p align="center"><img src="media/gallery/22_passes.jpg" width="860" alt="Kalimdor with its passes and tunnels, and the cave on the info bar that shows and hides them"></p>

<p align="center"><img src="media/gallery/23_tunnel.jpg" width="860" alt="The hidden tunnel to Ravenholdt Manor: the 3D arrow in front of it, the inside, the manor behind it, and the tunnel on the map and the Minimap"></p>

<p align="center"><img src="media/shot_corpse_3d.png" alt="Live in-game true-3D navigation arrow pointing to your corpse with distance and ETA"> <img src="media/arrows_3d_showcase.png" width="440" alt="All 8 true-3D perspective navigation arrow styles across 5 angles"></p>

### 8. Zone Info Plaque & World Data
- Hand-painted 3-slice antique-bronze **Zone Info Plaque** (`InfoBar.tga`) in the middle under the map (inside its bottom edge when the big map fills the screen), showing:
  - Level-colored **Quest Level Range** (with Alliance/Horde skews)
  - Live-colored **Fishing Skill Requirement** (minimum & 100% no-getaway + subzone caveats)
  - Per-zone **Quest Progress** (`completed/total`)
  - Per-zone **Exploration Progress** (`explored/total (%)`)
  - Live **Continent Hover** readout when moving the cursor across Kalimdor / Eastern Kingdoms / Azeroth.
- Its place is fixed; **resize it (`70%–140%`)** in Settings or reset via `/nf reset`.
- Includes all **9 new WoW Forever 1.60.1 dungeons** (auto-deduplicated against Blizzard's native `DungeonEntrancePinTemplate` and `C_EncounterJournal`) plus full Classic Era Flight Masters, Coordinates bar, and Fade-While-Moving support.

### 9. Settings Tab: Turn Every Feature On or Off
Everything above can be switched on or off in the **Settings** tab (gear button or `/nf settings`), which has its own search box:
- **Exploration & Fog of War:** discovery pins, 4 discovery icon styles (`Compass`, `Spyglass`, `Cyan`, `Gold`), also show explored points, highlight area on hover, Auto-Next Explorer Tour, reveal unexplored fog, tint unexplored areas (`Blue`, `Sepia`, `Dark`, `Gold`, `None`).
- **Map & Compass:** open the panel with the World Map, hide low-level quests, Zone Info Plaque, profession NPCs, only my learned professions, opposite-faction profession NPCs, Minimap pins, the Minimap button, dungeon & raid entrances, 3D Navigation HUD + 9 selectable arrow styles (8 true-3D + Compass), use TomTom arrow instead of compass (when TomTom is loaded), hide it in combat, auto-clear on arrival, directions (roads, flights, Hearthstone, boats), flight times on the flight map, Right-click / Shift-click map navigation, Right-click Minimap navigation, hidden passes, zone entrances, corpse tracking.
- **Appearance & Tools:** map scale and Zone Info Plaque size (`70%–140%`) with reset, language (`EN / TR`), real Turkish letters or ASCII, and a status report in chat.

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
| **Quest row (Active)** | Left-click / Right-click / Badge (`Shift+Click`) / `Ctrl+Right-click` | Open Blizzard Quest Details / Set 3D Arrow / Toggle Quest Focus / Open Camelot Quest Action Menu |
| **Any quest row, while typing in chat** | Shift+Left-click | Link the quest in chat |
| **Quest row (Available/Locked)** | Left-click / Right-click / `Ctrl+Right-click` | Open native in-panel Quest Details / Set 3D Arrow to Giver or Starter / Open Camelot Quest Action Menu |
| **Questie Tracker quest** | Right-click | `Navigator Forever: 3D Arrow`, `Show in Panel`, and per-objective `3D Arrow` under `Objectives >` |
| **World Map quest / Questie icon / blob / POI** | Right-click (or Shift-click) | Point 3D Navigation Arrow without zooming out (empty map right-click still zooms out) |
| **Discovery pin (World Map)** | Left-click / Shift+Click | Set or clear 3D arrow / Guide to nearest unexplored point |
| **Profession / Dungeon / Flight pin** | Left-click | Point 3D Navigation Arrow |
| **Dungeon entrance, with Dungeon Journal loaded (Forever)** | Shift-click | Open that dungeon's page in Dungeon Journal |
| **Minimap, any spot or Questie icon** | Right-click | Point 3D Navigation Arrow there (again on the icon: clear it) |
| **3D Compass HUD** | Left-click / Shift+Click / Right-click / Alt+Drag | Open target map / Nearest discovery / Clear waypoint / Move HUD |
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
| `/nf reset` | `/nf sifirla` | Reset map scale, Zone Info Plaque size, and the positions of the HUD, the Quest Timers and the dungeon window |

---

## Installation

1. Download the latest `NavigatorForever-0.6.4.zip` release (or install via CurseForge).
2. Extract the `NavigatorForever` folder into your client's `Interface\AddOns\` directory:
   - WoW Forever: `...\World of Warcraft\_forever_\Interface\AddOns\NavigatorForever`
   - WoW Classic Era: `...\World of Warcraft\_classic_era_\Interface\AddOns\NavigatorForever`
3. Restart the game or run `/reload`.
4. Optional: install [Questie](https://www.curseforge.com/wow/addons/questie) for the **Quests** tab.

The interface starts in English (Turkish on a Turkish client). Type `/nf dil tr` for Turkish; the choice is saved.

---

## Development, Testing & Packaging

```powershell
# Regenerate NavigatorForever/MapData.lua from official wago.tools DB2 CSVs
python tools\fetch_map_data.py

# Run Lua 5.1 syntax check, unit tests, fake-game simulator, and global leak check
cd tools\test
npm install   # first time only
npm test
npm run globals

# Package CurseForge / GitHub release zip (.release/NavigatorForever-0.6.4.zip)
powershell -NoProfile -File tools\package.ps1
```

## Support

Navigator Forever is free. If it helps you, you can support its development on
[Buy Me a Coffee](https://buymeacoffee.com/plusworks).

## License

All rights reserved: see [LICENSE](LICENSE). Navigator Forever is free to use and its source is open to read, but its code
and its road network may not be copied into other addons or uploaded elsewhere without permission. Versions up to 0.4.1
were published under the MIT License and stay under it.

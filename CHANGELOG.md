# Changelog

## 0.3.8

- **Quest timer bars in Forever's own art:** the bars in the `Quest Timers` window are drawn like the game's breath bar and cast bar on WoW Forever: its fill, background and frame, with the time left in the text box under the bar. The fill is the breath bar's, a channel's green once the quest is complete, and an interrupted cast's red in its last minute. Classic Era keeps a plain bar in the same colours.
- **`Time Left:` in the quest list too:** a timed quest's row says `Time Left: 34:30` (`Kalan Süre: 34:30` in Turkish) instead of `34:30 left`, as the timer window does; the tag widens to keep it on one line and the quest's name gives way.
- **The timer window under the minimap's menus:** the `Quest Timers` window sits in the minimap's own layer, below it, so a minimap button bin or menu opened over it covers it whole instead of slipping between its parts.
- **Timer test:** `/nf timer` (`/nf sure`) puts made-up timers of 1:30 and 45:00 on the first two quests of your Quest Log, so the countdown, its tooltip line and the timer window can be seen without a timed quest. The short one turns red and runs out; run the command again to stop it.

### Türkçe

- **Görev süresi çubukları Forever'ın kendi görünümünde:** `Görev Süreleri` penceresindeki çubuklar WoW Forever'da oyunun nefes ve büyü çubuğu gibi çizilir: aynı dolgu, zemin ve çerçeve; kalan süre çubuğun altındaki yazı kutusunda. Dolgu nefes çubuğununki, görev tamamlanınca kanal büyüsünün yeşili, son dakikada kesilen büyünün kırmızısı. Classic Era'da aynı renklerde düz bir çubuk kalır.
- **Görev listesinde de `Kalan Süre:`:** Süreli görevin satırında `Kalan 34:30` yerine, süre penceresindeki gibi `Kalan Süre: 34:30` yazar; etiket tek satırda kalacak kadar genişler, görevin adı ona yer açar.
- **Süre penceresi minimap menülerinin altında:** `Görev Süreleri` penceresi minimap'in kendi katmanında, onun altında durur; üstüne açılan bir minimap simge kutusu ya da menü pencerenin parçalarının arasına girmeden onu bütün olarak örter.
- **Süre testi:** `/nf sure` (`/nf timer`) Görev Günlüğündeki ilk iki göreve 1:30 ve 45:00'lık sahte süreler verir; süreli görev olmadan geri sayım, tooltip satırı ve süre penceresi görülebilir. Kısa olan kırmızıya döner ve biter; komut tekrar yazılınca test kapanır.

## 0.3.7

- **Timed quests count down:** a quest with a timer shows its time left in its row instead of `Active` - `34:30 left`, or `1:02:05 left` past an hour - counting down while the panel is open: light blue like Questie's timer, green once the quest is complete, red in its last minute. Its tooltip says `Time left: 34 min 30 sec`.
- **Quest timers on screen:** running quest timers are also shown with the map closed, in a small window in the game's own frame art like its Clock: a pocket-watch icon and `Quest Timers` in its title, the game's close button, and per timed quest its name over a bar that empties as the time runs out, `Time Left: 34:30` on it (blue, green once the quest is complete, red in its last minute). The bar's length is the time the game allows the quest, or on Classic Era the longest time left seen, kept over a reload. Drag the window to move it; its X closes it until another timed quest starts; Settings > Reset puts it back under the navigation arrow and `Show Quest Timers on Screen` turns it off. It sits above other addons' texts near the minimap. The time is read from the game's own quest timer (on Classic Era without touching the Quest Log's selection).
- **Minimap button on the minimap's rim:** the Navigator Forever button sits on the outer rim of the minimap whatever its size, so it no longer drifts inside Forever's larger round minimap, and it follows the edge of a square minimap; it moves when the minimap is resized.

### Türkçe

- **Süreli görevler geri sayar:** Süresi olan bir görevin satırında `Aktif` yerine kalan süre yazar (`Kalan 34:30`, bir saati geçince `Kalan 1:02:05`) ve panel açıkken geri sayar: Questie'nin zamanlayıcısı gibi açık mavi, görev tamamlanınca yeşil, son dakikada kırmızı. Tooltip'te `Kalan süre: 34 dk 30 sn` yazar.
- **Görev süreleri ekranda:** Çalışan görev süreleri harita kapalıyken de oyunun Saat penceresi gibi küçük bir pencerede görünür: başlıkta cep saati simgesi ve `Görev Süreleri`, oyunun kapatma düğmesi; her süreli görev için adı ve süre bittikçe boşalan, üstünde `Kalan Süre: 34:30` yazan bir çubuk (mavi, görev tamamlanınca yeşil, son dakikada kırmızı). Çubuğun boyu oyunun görev için verdiği süredir; Classic Era'da görülen en uzun kalan süre kullanılır ve `/reload` sonrası da hatırlanır. Pencere sürüklenerek taşınır; X onu yeni bir süreli görev başlayana kadar kapatır; Ayarlar > Sıfırla onu okun altına geri koyar, `Görev Sürelerini Ekranda Göster` kapatır. Minimap yanındaki başka eklentilerin yazılarının üstünde durur. Süre oyunun kendi görev zamanlayıcısından okunur (Classic Era'da Görev Günlüğü'ndeki seçimi değiştirmeden).
- **Minimap düğmesi minimap'in kenarında:** Navigator Forever düğmesi minimap'in boyutu ne olursa olsun dış kenarında durur; Forever'ın daha büyük yuvarlak minimap'inde içeri kaymaz, kare minimap'te kenarı izler ve minimap yeniden boyutlanınca yerini günceller.

## 0.3.6

- **Own 3D arrow only (no Blizzard Map Pin) & cleaner World Map controls:** setting a destination from Navigator Forever now drives only Navigator Forever's own 3D Navigation Arrow (or TomTom when chosen) and no longer places Blizzard's yellow/blue Map Pin on the map. World Map buttons, discovery pins and the Zone Info Plaque no longer rely on right-click (so you never accidentally zoom out of a zone): **Left-click** the discovery icon on the Zone Info Plaque to toggle discovery pins on/off, **Left-click** a discovery pin to set or clear the 3D arrow, and **Shift-click** for the nearest unexplored point. On the World Map itself, **Right-clicking** (as well as **Shift-clicking**) a quest turn-in (`?`), objective (`...`), blue quest area, **Questie icon** (right-click), or POI now points the 3D arrow there **without zooming out**; right-clicking empty map terrain still zooms out normally.
- **Collapsible Crafting, Profession and Class quest categories on every map:** Crafting (`Craftsman's Writ`), Camping, Fishing, Cooking, First Aid, primary profession and your own Class quests now appear in their own Blizzard Quest Log-style collapsible category bars (`[ Crafting  - ]`, `[ Fishing  + ]`, `[ Mage  + ]`) on every zone and continent map. Categories with work in the zone you are viewing open expanded and bright (with `Here` on active rows); active quests whose work is in another zone stay neatly collapsed (`+`) until clicked, display their target zone right on the row, and right-clicking jumps the World Map straight to that zone while pointing the 3D arrow at the objective or turn-in NPC. Item-started writs you do not own are never listed as available, and generic trade reagents do not leak quests onto unrelated maps.
- **Only your faction's quests:** the zone's quest list leaves out the other faction's quests, as Questie's map does, and keeps the ones both share. A quest counts as the other faction's when it raises only that side's reputation (`+75 Stormwind` for a Horde character), or when its quest givers - or, for a quest started by an item, the NPCs that take it back - are friendly only to that side. A quest in your Quest Log or already done is never left out. The zone's quest counts change with it.
- **Quest tooltip like the game's own:** the Quest Log tooltip's layout and colours - the quest's name in gold, its objective summary in white, then the objectives as `- 0/4 Thick Leather` with how many are left (grey once done), and the click hints as green `<...>` lines. A finished quest says `Ready for turn-in` in green. The Status and Objectives headers are gone; chain, rewards and quest giver stay below, and a long reputation reward wraps between factions instead of making the tooltip very wide. The tooltips of the panel's rows open downwards beside the row, a little apart from the panel, and stay inside the map window instead of running over its top.
- **Elite quests marked as in Questie:** an elite (group) quest shows `+` in its level, `[46+] The Mind's Eye`; a raid's quest under a dungeon header gets `R` instead of `D`.
- **Arrival auto-clear also works inside child maps:** reaching a waypoint (or a map pin you manually placed with Ctrl+Click) now clears cleanly also when you stand on a smaller map inside the target's zone (a town or a cave). Before, the arrival check only ran on the exact map of the target.
- **Complete quests say so:** in the Quests tab an active quest whose objectives are all done shows `Complete` in green instead of `Active` (`Tamamlandı` in Turkish), and its tooltip says it is ready to turn in.
- **Dungeon quests in the zone of their entrance:** the Quests tab now also lists the quests of each dungeon whose entrance is in the zone, such as Krol'dok Stronghold's in Riverglades. Questie files them under the dungeon, so an active dungeon quest was missing from `Active` before. They come after the zone's own quests, under a header with the dungeon's name and icon, in every filter (`All`, `Avail`, `Active`, `Chain`). Each such row also has a `D` after its level (`[41] D Key Ingredients`), its tooltip names the dungeon, the search finds it by that name, and the zone's quest count includes them.

### Türkçe

- **Yalnızca kendi 3D okumuz (Blizzard Map Pin kaldırıldı) & sadeleştirilmiş harita kontrolleri:** Navigator Forever'dan bir hedef seçildiğinde haritaya artık Blizzard'ın sarı/mavi Map Pin'i konmaz; yalnızca Navigator Forever'ın kendi 3D Navigasyon Oku (veya seçildiyse TomTom) çalışır. Dünya Haritası üzerindeki butonlar, keşif pinleri ve Bölge Bilgi Çubuğu artık sağ tık gerektirmez (yanlışlıkla bölgeden çıkmaz): Bölge Bilgi Çubuğundaki keşif simgesine tek **Sol Tık** keşif noktalarını açıp gizler, keşif pinine **Sol Tık** 3D oku koyar veya kaldırır, **Shift+Tık** en yakın keşif noktasına yönlendirir. Haritada görev teslimi (`?`), hedef (`...`), mavi görev alanı, **Questie harita ikonu** (sağ tık) veya POI üstüne **Sağ Tık** (ya da **Shift+Tık**) yapınca **bölgeden çıkmadan** 3D ok o noktaya döner; boş haritada sağ tık yine normal şekilde bölgeden çıkar.
- **Her haritada açılır-kapanır Zanaat, Meslek ve Sınıf kategorileri:** Zanaat (`Craftsman's Writ`), Kampçılık (`Camping`), Balıkçılık (`Fishing`), Aşçılık, İlk Yardım, ana meslek ve kendi Sınıf (`Mage` vb.) görevlerin her bölge ve kıta haritasında Blizzard Görev Günlüğü tarzında açılır-kapanır ayrı başlıklarla (`[ Zanaat  - ]`, `[ Balıkçılık  + ]`, `[ Mage  + ]`) görünür. Baktığın haritada işi olan kategoriler açık ve parlak gelir (`Bu bölgede`); işi başka bölgede olan aktif görevler kapalı (`+`) durur, satırda hedef bölge adını gösterir ve sağ tıkla haritayı doğrudan o bölgeye geçirip 3D oku hedefe çevirir. Sende olmayan eşyayla başlayan yazıtlar `Alınabilir` diye listelenmez ve genel ticaret malzemeleri görevleri ilgisiz haritalara sızdırmaz.
- **Yalnızca kendi fraksiyonunun görevleri:** Bölge görev listesi karşı fraksiyonun görevlerini (itibar ödülü, görev veren ya da teslim NPC'sine göre) dışarıda bırakır; ortak görevler, Görev Günlüğündekiler ve tamamlananlar korunur. Bölge görev sayacı da buna göre güncellenir.
- **Blizzard Görev Günlüğü görünümünde tooltip'ler:** Görev adı altın, hedef özeti beyaz, canlı hedefler `- 0/4 Thick Leather (4 kaldı)` şeklinde (bitenler gri), tıklama ipuçları yeşil `<...>` satırlarıyla gösterilir. Biten görevlerde yeşil `Teslim edilmeye hazır` yazar; uzun itibar ödülleri satır kırarak sığar ve satır tooltip'leri harita penceresinin içinde kalacak şekilde aşağı doğru açılır.
- **Elit (`+`) ve Raid (`R`) etiketleri:** Elit (grup) görevleri seviyesinde `+` (`[46+] The Mind's Eye`), zindan başlığı altındaki raid görevleri `D` yerine `R` etiketi taşır.
- **Alt haritalarda (şehir/mağara) varışta otomatik temizleme:** Hedefe (veya Ctrl+Tık ile manuel koyduğun bir harita pinine) bölgenin içindeki küçük bir alt haritada ulaştığında da navigasyon otomatik temizlenir.
- **Tamamlanan aktif görevler yeşil `Tamamlandı` yazar:** Tüm hedefleri biten aktif görevlerde `Aktif` yerine yeşil `Tamamlandı` (`Complete`) etiketi ve tooltip'te `Teslim edilmeye hazır` görünür.
- **Girişi bölgede olan zindan görevleri:** Girişi baktığın bölgede olan zindanların görevleri (ör. Riverglades'te Krol'dok Stronghold) tüm filtrelerde (`Tümü`, `Alınabilir`, `Aktif`, `Ön Görev`) kendi zindan başlığı ve simgesi altında, seviyeden sonra `D` etiketiyle (`[41] D Key Ingredients`) listelenir, zindan adıyla aranabilir ve bölge görev sayacına dahil edilir.

## 0.3.5

- **Shift-click on the World Map instead of right-click:** Shift-click a quest turn-in (`?`), an objective (`...`), a blue quest area or a point of interest drawn by the game, and the 3D arrow points there while the game's map pin marks the spot (on the game's quest icons this replaces its own Shift-click, which untracked the quest). Right-click is the game's again: it zooms out and no longer mixes with the map pin. A pin placed with Ctrl+Click is the arrow's target, and Ctrl+Click on the pin removes both. Questie's own map icons keep their Shift-click (Questie hides a quest with it), and with the chat input open Shift-click still links the quest in chat. The Settings box is now `Shift-Click Map Quests to Navigate`.
- **Dungeon Journal from the map:** on WoW Forever, when the Dungeon Journal addon is loaded, Shift-clicking a dungeon entrance on the World Map or the Minimap opens that dungeon's page in Dungeon Journal, and the entrance tooltip says so. Raid entrances, and all entrances without Dungeon Journal, still get a waypoint. Neither Forever nor Classic Era has dungeon maps of its own, so Navigator Forever cannot open one itself.

## 0.3.4

- **The Quests tab opens on your active quests:** each time you open the World Map, the list starts on `Active`, the quests from your Quest Log in that zone, instead of `All`. In a zone where you have none it starts on `Avail`. A filter you pick stays until you close the map.

## 0.3.3

- **Quest names in the game's difficulty colours:** in the Quests tab, its tooltips, the quest detail title and the chain list, quest names now use the same grey, green, yellow, orange and red as Blizzard's Quest Log, active quests included (they used to be always green). A quest that is too low for you also gets a grey icon. Locked quests keep a dim name, with only their level in the difficulty colour.

## 0.3.2

- **Quick show/hide for discovery pins on the Zone Info Plaque:** click the discovery icon and count (`16/26 (62%)`, or `Azeroth:` on a continent map) right on the bottom-right bronze plaque without opening Settings — **Left-click** shows discovery pins on the World Map and Minimap, **Right-click** hides them. When hidden, the icon and count dim on the plaque so the state is visible at a glance, and the Settings checkbox stays in sync.

## 0.3.1

- **New 3D navigation arrow:** the arrow is now drawn as a solid 3D piece that turns with you, so ahead, left, right and behind are clear at a glance. Eight styles: **Crest 3D** (default), **Gold 3D**, **Spear 3D**, **Chevron 3D**, **Crystal 3D**, **Obsidian**, **Frost 3D** and **Drake 3D**. The bronze **Compass** ring of earlier versions is still there as a ninth choice. The arrow's centre is green when you face the target, gold when it is to your side and red when it is behind you or on a corpse run.
- **Pick the arrow style** in Settings (Map & Compass, a grid with a small preview of each) or with `/nf style [name]` (`/nf stil`). It changes at once, no `/reload` needed.
- The `/nf` help line now also lists `/nf style`, `/nf letters` and `/nf reset`.

## 0.3.0

- **Renamed to Navigator Forever** (it was Map Forever; another CurseForge addon already uses that name). The addon folder is now `NavigatorForever`, the command is `/nf` (`/navigatorforever`), settings are saved in `NavigatorForeverDB`, and the logo reads NAVIGATOR FOREVER.
- **TomTom support:** when TomTom is loaded, Navigator Forever asks once whether to use its own 3D compass or TomTom's arrow. With TomTom, every target (quests, discovery points, professions, dungeons, flights, map right-click, `/nf way`, corpse) becomes one TomTom waypoint and the compass stays hidden. Switch any time in Settings (`Use TomTom Arrow Instead of Compass`, shown only when TomTom is loaded) or with `/nf arrow compass|tomtom` (`/nf ok pusula|tomtom`).
- **Updating from Map Forever 0.2.3:** delete the old `MapForever` folder from `Interface\AddOns` and restart the game. Settings start fresh; to keep them, copy `WTF\Account\<account>\SavedVariables\MapForever.lua` to `NavigatorForever.lua` in the same folder and replace `MapForeverDB` with `NavigatorForeverDB` inside it.

## 0.2.3

- **Language follows the game client:** new installs start in English (Turkish on a `trTR` client) and print a one-time hint; `/mf dil tr` switches to Turkish and the choice is saved. Existing installs keep their saved language.
- **4-tab right-docked panel** (`Quests` / `Explore` / `Profs` / `Settings`) built from Blizzard's own Quest Log art. On WoW Forever it opens with the World Map (`M`) in the Quest Log slot (`openPanelWithMap`), follows Blizzard's collapse/expand and maximize buttons, uses the game's live font, and has a search box, a clickable Quest Log counter (`Quests: 39/40`, click or `Esc` for Blizzard's Quest Log) and a gear button.
- **Quests tab:** lists the current zone's quests you have not done yet, the ones in your Quest Log and the starters of quest chains, with counts on the `All` / `Avail` / `Active` / `Chain` filters, a zone header (level range, fishing skill, quest and exploration progress) and a **Hide low-level quests** box (`GetQuestGreenRange()`; active quests always stay). Rows show XP, money and reputation rewards. Left-click an active quest for Blizzard's Quest Details (`< Back` returns to the list), any other quest for Map Forever's own detail view (rewards, giver and turn-in coordinates, prerequisite and next-in-chain links, `Start Navigation` / `Guide to Starter` / `Guide to Turn-in`); right-click points the 3D arrow at the quest giver or chain starter. The Quests tab needs Questie installed (read at runtime; nothing from Questie is bundled).
- **`3D Navigate` button** on Blizzard's Quest Details page (and Classic Era's `QuestLogFrame`) that points the arrow at the selected quest's objective or turn-in.
- **Profs tab and profession pins:** 35 verified NPCs for 9 professions with coordinates: Expert (125–225) book vendors and trainers, Artisan (225–300) trainers and quests, and specialization quest givers. `My Profs` (default, `onlyMyProfessions`) shows only your learned professions with your live rank; `150 Book`, `225+ Quest` and `All` cover every profession. Clicking a row opens its map and sets the 3D arrow.
- **Minimap pins:** Map Forever's map pins (professions, discovery points, dungeons, Classic Era flight masters and waypoints) also appear on the Minimap, square or round, rotating or not, with tooltips and click-to-navigate (`showMinimapPins`).
- **World Map right-click navigation** through Blizzard's own handlers: right-click a quest turn-in, objective, blue quest area, Questie icon or POI to point the 3D arrow there; right-clicking empty terrain still zooms out. Blizzard map pins you place are followed by the arrow and survive `/reload`.
- **3D Navigation HUD:** hand-painted bronze compass ring, iron spearhead and color-changing crystal core; metric/yard distance and live ETA; clears itself and Blizzard's map pin within ~18 yards of the target (`autoClearOnArrival`); hides in combat and comes back afterwards (`hideHudInCombat`); no more hover tooltip.
- **Exploration:** Blizzard's Fog of War stays intact by default (`revealFog = false`); hovering a discovery pin draws a flat translucent outline of the area instead of revealing terrain. Discovery pin style can be switched live in Settings (or via `/mf icon`) between 4 custom styles: **Compass** (blue-gold logo medallion, default), **Spyglass** (antique bronze), **Cyan** star, and **Gold** star.
- **Zone Info Plaque:** bronze bar at the bottom right (level range, fishing skill, quest progress, exploration %), draggable and resizable from 70% to 140% (`/mf reset` puts it back).
- **Dungeons:** added the 9 new WoW Forever 1.60.1 dungeons. Dungeon pins are off by default on Forever, which draws its own entrances, and an entrance Blizzard already shows is never drawn twice.
- **Fixed** Lua errors in combat on WoW Forever 1.60.1 caused by hidden ("secret") speed, facing and map values, and replaced the invalid `CORPSE_POSITION_UPDATE` event with `CORPSE_IN_RANGE` / `CORPSE_OUT_OF_RANGE`.
- New slash commands `/mf quests` (`gorev`), `/mf prof` (`meslek`), `/mf settings` (`ayar`) and `/mf icon` (`ikon`).

## 0.2.2

- Redesigned 3D Navigation Arrow HUD readouts for clarity: crisp `FRIZQT` outlined typography, metric distance (`m` / `km` in Turkish, `yd` in English), live travel ETA based on actual movement speed (`GetUnitSpeed`), and an explicit separate discovery-points-remaining line (`13 keşif noktası kaldı`).
- Added automatic Corpse Tracking on death (`C_DeathInfo.GetCorpseMapPosition` + cross-zone continent bearing fallback): automatically points the 3D Navigation Arrow to your corpse when you die/release spirit, shows `"Canlanabilirsin!"` / `"In rez range!"` within 40 yards, and automatically restores your previous waypoint upon resurrection.

## 0.2.1

- Added per-zone completed/total quest progress (`Quests: X/Y`) in the Zone Info Bar, Continent Hover readout, Camelot panel header, and `/mf status` via optional live Questie runtime interop (excludes repeatable, event, and wrong-faction/class quests).
- Added a `Keşif` / `Görev` (`Explore` / `Quests`) tab switcher inside the Camelot panel so players can inspect missing quests (Available, Active, Chain) and click any missing quest to route the 3D Navigation Arrow straight to its quest giver.
- Moved the Zone Info Bar to `BOTTOMRIGHT` (left of the QuestLog toggle) so long top-center subzone names never overlap it, and compacted the Camelot panel so it fits cleanly inside the WorldMap frame.

## 0.2.0

- Replaced navigation arrow HUD with custom 3D-beveled `Arrow.tga` + `CompassRing.tga`, zero-clutter floating layout, and dynamic Emerald → Gold → Crimson heading colors.
- Fixed Discovery Pin frame level (`PIN_FRAME_LEVEL_GROUP_MEMBER - 40`, above map art and Questie, below player arrow & party dots) and switched pins to custom Electric Cyan `DiscoveryPin.tga` with pulsing Gold active target highlight.
- Added verified Quest Level Ranges (with Alliance/Horde skews) and Fishing Skill requirements (min + 100% no-getaway + subzone caveats, live-colored against your effective Fishing skill) for all 45 WoW Forever zones, 41 Classic Era zones, and 6 capitals.
- Added sleek `TOPRIGHT` Zone Info Pill (`Lv · Fishing · Exploration %`) that also serves as a zero-collision Continent Hover readout (replacing the cluttered continent boxes).
- Upgraded Map Forever toggle button to a native `32x32` circular bronze button stacking cleanly below Blizzard's Tracking Pin & Questie at `TOPLEFT`, and styled the popover panel with WoW Forever / FlareUI unified Camelot art (`UI-Background-Rock`, `heavybronze-frame-basic`, `common-dropdown-c-button`, `checkbox-minimal`) plus a clickable Remaining Discovery Points list.
- Removed redundant Forever defaults (coordinates bar, flight masters, fade-while-moving) that WoW Forever 1.60.1 already includes natively; kept them enabled on Classic Era.

## 0.1.0

- Initial release supporting WoW Forever (1.60.1) and Classic Era (1.15.9) in one TOC.
- Generated full official DB2 map overlay, HitRect discovery regions, and Flight Master coordinates for all 45 WoW Forever zones (including Zephras Isle, Riverglades, Shen'dralas, and Mount Hyjal) and all 41 Classic Era zones.
- Added clickable Discovery Pins with hover area highlights, live `MAP_EXPLORATION_UPDATED` tracking, click-to-waypoint, and Auto-Next Explorer Tour routing.
- Added taint-safe Fog of War reveal & 5 color tint presets rendered on a separate child frame.
- Added Zone & Continent exploration progress badges, zone level ranges, Flight Master pins, and Dungeon/Raid entrances.
- Added Camelot-styled popover menu, Player/Cursor coordinates bar, Explorer Compass HUD, map scale & fade-while-moving, Minimap & Addon Compartment buttons, and TR/EN localization.

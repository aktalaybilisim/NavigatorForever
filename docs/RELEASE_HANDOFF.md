# Navigator Forever — CurseForge & GitHub Release Handoff Guide

This document gives the release/upload agent every exact detail required to package and upload **Navigator Forever** to **CurseForge** (`authors.curseforge.com`) and **GitHub Releases** without guessing or missing fields.

---

## 1. Project Identity & Metadata

- **Addon / Display Name:** `Navigator Forever`
- **Addon Folder (Zip Root):** `NavigatorForever/`
- **Current Version:** `0.3.12` (synced across `NavigatorForever/NavigatorForever.toc`, `NavigatorForever/Data.lua`, `README.md`, `README.tr.md`, `CHANGELOG.md`)
- **Author:** `aktalaybilisim`
- **License:** `MIT`
- **Source Repository:** `https://github.com/aktalaybilisim/NavigatorForever`
- **CurseForge Project:** ID `1858048`, slug `navigator-forever` (`https://authors.curseforge.com/#/projects/1858048/files`). Created 2026-12-07 with file 0.3.0 and all 10 screenshots (the two Settings shots had their "Map Forever" text redrawn as "Navigator Forever" in Friz Quadrata 13 px). File 0.3.1 added the same day, with the new description and the two 3D arrow images, so Media holds 12 images.
- **Donation Link:** `https://buymeacoffee.com/plusworks` (in both READMEs and at the end of both halves of `docs/curseforge.md`, from 0.3.5)
- **Game:** World of Warcraft
- **Supported Game Versions (single `.toc`):**
  - **WoW Forever (`1.60.1`)** — `Interface: 16001`
  - **WoW Classic Era (`1.15.9`)** — `Interface: 11509`
- **Release Type:** `Release`
- **CurseForge Relations:** Questie as **Optional Dependency** (the Quests tab needs it; everything else works without it).
- **Default Language:** English on every client except `trTR`; `/nf dil tr` switches to Turkish (saved per account).
- **Recommended CurseForge Categories:**
  - Primary: **Map & Minimap**
  - Secondary: **Quests & Leveling**, **Professions**

---

## 2. Short Summary (CurseForge Summary Field)

> **EN (CurseForge Summary field, one line):**
> What is left in your zone (quests, discovery points, profession trainers) beside the World Map, and a 3D compass that takes you there.

---

## 3. Full Description (CurseForge Description Tab)

- Use the markdown from **`docs/curseforge.md`** verbatim: the whole English text first, then `---` and `## Türkçe` (keep `docs/curseforge.md` identical to what is published on CurseForge).
- Full feature documentation and usage guides live in **`README.md`** (English) and **`README.tr.md`** (Turkish).

---

## 4. Logo & Media Assets

- **Project Logo / Icon:** `media/NavigatorForever_logo-400.png` (400×400 PNG) or `media/NavigatorForever_logo.png` (800×800 PNG).
- **Preview Graphics Already in `media/`:**
  - `media/NavigatorForever_logo-400.png` — Main addon emblem
  - `media/arrows_3d_showcase.png` — All 8 true-3D perspective navigation arrow styles across 5 angles
  - `media/arrow_preview.png` — Classic Compass Ring & Arrow preview
  - `media/infobar_preview.png` — Antique-bronze Zone Info Plaque preview
  - `media/wow_assets_preview.png` — Custom WoW-native hand-painted UI assets overview
- **In-Game Screenshots (player names already blurred, embedded in both READMEs):** `media/shot_navigation.png` (quest detail + 3D compass + map pin), `media/shot_corpse_3d.png` (live in-game true-3D navigation arrow on corpse run), `media/shot_discovery_toggle.png` (Zone Info Plaque quick Show/Hide discovery pins button + live tooltip), `shot_quests.png`, `shot_quest_detail.png`, `shot_chains.png`, `shot_blizzard_questlog.png`, `shot_profs_all.png`, `shot_profs_225.png`, `shot_profs_150.png`, `shot_settings.png`, `shot_settings_2.png`. CurseForge Media has the cards of `media/gallery/` instead.
- **In-Game Screenshots Checklist:** Before uploading any live in-game screenshots to CurseForge Media, always check for other players' names/chat and blur them with `tools/blur_names.ps1`. Never expose the user's email or Battle.net/account name.

---

## 5. Pre-Upload Verification & Packaging Commands

Run from the repo root:

```powershell
# 1. Run full automated Lua 5.1 syntax check, unit tests, fake-game sim, and global check
Push-Location tools\test
npm test
npm run globals
Pop-Location

# 2. Build clean CurseForge/GitHub zip at .release\NavigatorForever-0.3.12.zip
powershell -NoProfile -File tools\package.ps1
```

First release only: the GitHub repository does not exist until it is created. Run `git init -b main`, commit, then `gh repo create aktalaybilisim/NavigatorForever --public --source . --push`, so the TOC `X-Website` link works.

Expected zip layout (forward slashes, `NavigatorForever/` at zip root):
- `NavigatorForever/NavigatorForever.toc`
- `NavigatorForever/Data.lua`
- `NavigatorForever/MapData.lua`
- `NavigatorForever/Explore.lua`
- `NavigatorForever/Core.lua`
- `NavigatorForever/UI.lua`
- `NavigatorForever/Media/Arrow.tga`
- `NavigatorForever/Media/ArrowGem.tga`
- `NavigatorForever/Media/Arrow3D_*.tga` (16 files: 8 true-3D 88-angle styles × body + tintable core)
- `NavigatorForever/Media/CompassRing.tga`
- `NavigatorForever/Media/DiscoveryPin.tga`
- `NavigatorForever/Media/DiscoverySpyglass.tga`
- `NavigatorForever/Media/DiscoveryStar.tga`
- `NavigatorForever/Media/InfoBar.tga`
- `NavigatorForever/Media/Logo.tga`

---

## 6. CurseForge File Upload Changelog (v0.3.12)

Use the `## 0.3.12` section of `CHANGELOG.md` verbatim (both the English half and `### Türkçe` half) as the CurseForge file changelog and the GitHub release notes (Display Name: `Navigator Forever 0.3.12`). Cut it with:

```bash
awk '/^## 0.3.12/{f=1;next}/^## /{f=0}f' CHANGELOG.md > .release/notes-0.3.12.md
```

For `0.3.12` the GitHub release (with the zip) was created and the file (File ID `10326523`, `1.60.1` + `1.15.9`, Release) was uploaded on 2026-12-15 (approved the same day), and the live Description tab was synced with `docs/curseforge.md`; `0.3.0` to `0.3.11` are approved on CurseForge. The project's Donation Method is BuyMeACoffee, user `plusworks` (General tab).

**Store page with picture cards (2026-12-15):** the live Description is `docs/curseforge.md` from its first bold line on (checked word by word after a reload; the editor only turns `---` into `***`). Its pictures are linked from `media/gallery/` on `main`, so a card changed there changes on the page too. The same 11 cards are all there is in Media, titled with their headlines and without a Feature Media star, so the page starts with `01_hero`. Render them with `python tools/gallery/cards.py [02 05]`, preview the page with `python tools/gallery/preview.py`. Headless Edge sometimes leaves the bottom 63 px of a card unpainted: look at each card, and render it again if so. The 13 plain images from before (`media/shot_*.png` and `arrows_3d_showcase.png`) were deleted from Media the same day, as the user asked.

**Quest timers on CurseForge (2026-12-13):** `media/shot_quest_timers.png` was the 13th Media image until 2026-12-15, titled `Quest Timers window: a bar per timed quest, in the game's own timer-bar art`, and the Description tab has the `Quest timers` / `Görev süreleri` bullets from `docs/curseforge.md`. 0.3.8 is approved.

---

## 7. Architecture Summary (Quick Reference)

| File | Role |
|---|---|
| `NavigatorForever/Data.lua` | Version (`0.3.12`), client detection (`ns.isForever`/`ns.isClassicEra`), default language from `GetLocale()` (`ns.lang`), `ns.isSecret`, Turkish font fallback `ns.T`, `ns.DEFAULTS`, 9 navigation arrow styles (`ns.ARROW_STYLES`), 4 discovery icon styles (`ns.DISCOVERY_ICONS`), verified `ns.ZONE_INFO` (levels & fishing), `ns.DUNGEONS` (incl. 9 Forever dungeons), `ns.PROF_META` & `ns.PROFESSION_NPCS` (35 NPCs). |
| `NavigatorForever/MapData.lua` | Generated official Blizzard DB2 overlay, HitRect discovery regions, and Flight Master coordinates for 45 Forever + 41 Classic zones (`tools/fetch_map_data.py`). |
| `NavigatorForever/Explore.lua` | Pure logic (unit-testable): zone analysis, tile slicing, nearest point, compass bearing/heading colors, metric/yard distance, ETA, level/fishing/quest colors, `isLowLevelQuest`. |
| `NavigatorForever/Core.lua` | Event handling (`pcall`-guarded `RegisterEvent`), Fog of War taint-safe child overlay hook, learned-profession detection (`GetProfessions`/`C_SkillInfo`/`GetSkillLineInfo`), optional Questie runtime interop (quest data, two-way Quest Focus sync, Questie Tracker right-click menu integration), lightweight zone-count & exploration caching, active/per-objective quest nav resolver, chat link / share / abandon helpers, waypoint/arrival auto-clear, corpse tracking, slash commands. |
| `NavigatorForever/UI.lua` | World Map canvas pins & flat alpha-masked silhouettes, Minimap pin overlay, 4-tab right-docked Camelot panel with two-way Quest Focus badges & cross-zone pinned card, Camelot Quest Action Menu (`...` / `Ctrl+Right-click`), progressive time-budgeted continent map loading, collapsible Crafting/Profession/Class & Dungeon quest sections & in-panel Quest Detail view, Quest Timers window, Quest Details `3D Navigate` button, draggable/resizable Zone Info Plaque (Left-click discovery toggle), 3D Navigation Compass HUD, World Map Right-click & Shift-click nav handler (incl. Questie icons), Dungeon Journal bridge for dungeon entrances. |

---

## 8. Privacy & Compliance Notes

- **License Cleanliness:** 100% original MIT code and hand-painted `.tga` textures; zero GPL code or QuestieDB data bundled (Questie interop is strictly optional runtime `pcall` lookup if the user already has Questie installed).
- **No Taint / Combat Safe:** Never writes custom fields onto Blizzard frames (weak-keyed tables only), uses `hooksecurefunc`/`HookScript` and official `AddCanvasClickHandler`, and guards secret values with `issecretvalue`.
- **Privacy:** Confirm no email addresses, BattleTags, or unblurred player names appear in screenshots or upload descriptions.

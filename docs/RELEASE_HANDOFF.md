# Map Forever — CurseForge & GitHub Release Handoff Guide

This document gives the release/upload agent every exact detail required to package and upload **Map Forever** to **CurseForge** (`authors.curseforge.com`) and **GitHub Releases** without guessing or missing fields.

---

## 1. Project Identity & Metadata

- **Addon / Display Name:** `Map Forever`
- **Addon Folder (Zip Root):** `MapForever/`
- **Current Version:** `0.2.3` (synced across `MapForever/MapForever.toc`, `MapForever/Data.lua`, `README.md`, `README.tr.md`, `CHANGELOG.md`)
- **Author:** `aktalaybilisim`
- **License:** `MIT`
- **Source Repository:** `https://github.com/aktalaybilisim/MapForever`
- **Donation Link (if requested):** `https://buymeacoffee.com/plusworks`
- **Game:** World of Warcraft
- **Supported Game Versions (single `.toc`):**
  - **WoW Forever (`1.60.1`)** — `Interface: 16001`
  - **WoW Classic Era (`1.15.9`)** — `Interface: 11509`
- **Release Type:** `Release`
- **CurseForge Relations:** Questie as **Optional Dependency** (the Quests tab needs it; everything else works without it).
- **Default Language:** English on every client except `trTR`; `/mf dil tr` switches to Turkish (saved per account).
- **Recommended CurseForge Categories:**
  - Primary: **Map & Minimap**
  - Secondary: **Quests & Leveling**, **Professions**

---

## 2. Short Summary (CurseForge Summary Field)

> **EN (recommended for CurseForge Summary, ~140 chars):**
> All-in-one Map, Minimap, Quest, Exploration & 150/225 Profession companion with 3D Compass HUD for WoW Forever (1.60.1) & Classic Era (1.15.9).

---

## 3. Full Description (CurseForge Description Tab)

- Use the exact bilingual English + Turkish markdown from **`docs/curseforge.md`** verbatim (keep `docs/curseforge.md` identical to what is published on CurseForge).
- Full feature documentation and usage guides live in **`README.md`** (English) and **`README.tr.md`** (Turkish).

---

## 4. Logo & Media Assets

- **Project Logo / Icon:** `media/MapForever_logo-400.png` (400×400 PNG) or `media/MapForever_logo.png` (800×800 PNG).
- **Preview Graphics Already in `media/`:**
  - `media/MapForever_logo-400.png` — Main addon emblem
  - `media/arrow_preview.png` — 3D Navigation Compass Ring & Arrow preview
  - `media/infobar_preview.png` — Antique-bronze Zone Info Plaque preview
  - `media/wow_assets_preview.png` — Custom WoW-native hand-painted UI assets overview
- **In-Game Screenshots (player names already blurred, embedded in both READMEs):** `media/shot_navigation.png` (quest detail + 3D compass + map pin), `shot_quests.png`, `shot_quest_detail.png`, `shot_chains.png`, `shot_blizzard_questlog.png`, `shot_profs_all.png`, `shot_profs_225.png`, `shot_profs_150.png`, `shot_settings.png`, `shot_settings_2.png`. Upload these to CurseForge Media.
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

# 2. Build clean CurseForge/GitHub zip at .release\MapForever-0.2.3.zip
powershell -NoProfile -File tools\package.ps1
```

First release only: the GitHub repository does not exist until it is created. Run `git init -b main`, commit, then `gh repo create aktalaybilisim/MapForever --public --source . --push`, so the TOC `X-Website` link works.

Expected zip layout (forward slashes, `MapForever/` at zip root):
- `MapForever/MapForever.toc`
- `MapForever/Data.lua`
- `MapForever/MapData.lua`
- `MapForever/Explore.lua`
- `MapForever/Core.lua`
- `MapForever/UI.lua`
- `MapForever/Media/Arrow.tga`
- `MapForever/Media/ArrowGem.tga`
- `MapForever/Media/CompassRing.tga`
- `MapForever/Media/DiscoveryPin.tga`
- `MapForever/Media/DiscoverySpyglass.tga`
- `MapForever/Media/DiscoveryStar.tga`
- `MapForever/Media/InfoBar.tga`
- `MapForever/Media/Logo.tga`

---

## 6. CurseForge File Upload Changelog (v0.2.3)

Use the `## 0.2.3` section of `CHANGELOG.md` verbatim as the CurseForge file changelog and the GitHub release notes (Display Name: `Map Forever 0.2.3`). Cut it with:

```bash
awk '/^## 0.2.3/{f=1;next}/^## /{f=0}f' CHANGELOG.md > .release/notes-0.2.3.md
```

---

## 7. Architecture Summary (Quick Reference)

| File | Role |
|---|---|
| `MapForever/Data.lua` | Version (`0.2.3`), client detection (`ns.isForever`/`ns.isClassicEra`), default language from `GetLocale()` (`ns.lang`), `ns.isSecret`, Turkish font fallback `ns.T`, `ns.DEFAULTS`, verified `ns.ZONE_INFO` (levels & fishing), `ns.DUNGEONS` (incl. 9 Forever dungeons), `ns.PROF_META` & `ns.PROFESSION_NPCS` (35 NPCs). |
| `MapForever/MapData.lua` | Generated official Blizzard DB2 overlay, HitRect discovery regions, and Flight Master coordinates for 45 Forever + 41 Classic zones (`tools/fetch_map_data.py`). |
| `MapForever/Explore.lua` | Pure logic (unit-testable): zone analysis, tile slicing, nearest point, compass bearing/heading colors, metric/yard distance, ETA, level/fishing/quest colors, `isLowLevelQuest`. |
| `MapForever/Core.lua` | Event handling (`pcall`-guarded `RegisterEvent`), Fog of War taint-safe child overlay hook, learned-profession detection (`GetProfessions`/`C_SkillInfo`/`GetSkillLineInfo`), optional Questie runtime interop, active quest nav resolver, waypoint/arrival auto-clear, corpse tracking, slash commands. |
| `MapForever/UI.lua` | World Map canvas pins & flat alpha-masked silhouettes, Minimap pin overlay, 4-tab right-docked Camelot panel & in-panel Quest Detail view, Quest Details `3D Navigate` button, draggable/resizable Zone Info Plaque, 3D Navigation Compass HUD, World Map right-click nav handler. |

---

## 8. Privacy & Compliance Notes

- **License Cleanliness:** 100% original MIT code and hand-painted `.tga` textures; zero GPL code or QuestieDB data bundled (Questie interop is strictly optional runtime `pcall` lookup if the user already has Questie installed).
- **No Taint / Combat Safe:** Never writes custom fields onto Blizzard frames (weak-keyed tables only), uses `hooksecurefunc`/`HookScript` and official `AddCanvasClickHandler`, and guards secret values with `issecretvalue`.
- **Privacy:** Confirm no email addresses, BattleTags, or unblurred player names appear in screenshots or upload descriptions.

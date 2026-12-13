# RiftDeck UI (v1.5.1)

RiftDeck UI is a combat HUD for **Azeroth Survivors Reborn** (WoW 3.3.5a client, `## Interface: 30300`). It supports English and Simplified Chinese (`enUS` / `zhCN`) automatically following the game's language setting.

## Screenshots

![Titan Astrolabe (brass) — Gilded bronze combat HUD in Blackwing Descent](docs/screenshots/theme-titan.jpg)
*Titan Astrolabe (`brass`) / 泰坦星穹 — 黑翼血环实战界面与鎏金古铜主题*

| Icecrown Runeforge (`black`) / 冰冠霜铁 | Voidwing Covenant (`dusk`) / 暗影裂隙 |
| :---: | :---: |
| ![Icecrown Runeforge (black)](docs/screenshots/theme-icecrown.jpg) | ![Voidwing Covenant (dusk)](docs/screenshots/theme-voidwing.jpg) |
| 巨龙之魂实战界面与战斗统计 | 冰冠堡垒实战界面、黑曜雕翼动作条与裂隙提示 |

| Jade Pavilion (`jade`) / 翠玉仙阁 | `/riftdeck` Settings / 界面设置 |
| :---: | :---: |
| ![Jade Pavilion (jade)](docs/screenshots/theme-jade.jpg) | ![RiftDeck UI Settings](docs/screenshots/settings-panel.jpg) |
| 温润青玉与鎏金云纹战斗界面 | 内置四套主题一键切换与框体解锁 |

## Install

- **In-game AddOns window**: Search and install **RiftDeck UI** once listed in the community catalog.
- **Manual install**: Extract the `RiftDeckUI` folder into `Interface/AddOns/` (so `Interface/AddOns/RiftDeckUI/RiftDeckUI.toc` exists). Keep the bundled `AzerothSurvivorsAPI` addon enabled, then restart the game (a full restart is required when new `.lua`/`.blp` files are added) and enter a run to see the HUD.

## Themes

Use `/riftdeck theme <id>` or open `/riftdeck` to switch between the four themes:
- **Titan Astrolabe / 泰坦星穹** (`brass` or `titan`): Forged antique gold, deep teal slate, and arcane astrolabe orb & rings.
- **Icecrown Runeforge / 冰冠霜铁** (`black` or `frost`): Compact low-profile saronite iron action bridge with frost-blue runes.
- **Voidwing Covenant / 暗影裂隙** (`dusk` or `void`): Gothic sculpted obsidian wings, central void glass orb, and keystone dash arch with recessed collar charge arcs.
- **Jade Pavilion / 翠玉仙阁** (`jade`): Imperial celadon jade, dark lacquer, antique gold cloud scrolls, and asymmetric 3+2 gear cabinet.

## Highlights

- **v1.5.1 Azeroth Survivors Reborn 0.8.14–0.8.17 Parity, Visual Refresh & Fixes**:
  - **0.8.14–0.8.17 Full Compatibility**: Added `Multi-Strike` 6th Offense stat slot (`AZS_CAPS_UPDATED`) and Jade rarity color; localized compact numbers (`万`/`亿` in `zhCN`, uppercase `K/M/B/T` with rounding promotion in other locales); masked `AzerothSurvivorsSurvivorsResources` subtree to prevent phantom holiday-currency clicks; hid late-attached `AzeriteIconFrame` cast rings on normal plates; added Rift Boss (`riftBoss`) violet 3D/edge pins & boss meter tracking; integrated `AZS_GetShield(unit)` absorbs, `AZSLOGGAP` throttled-hit sampling, passive heal filtering in Dual Wings combat text, clickable minimap `AZS_ToggleRunMap()`, `AZSRunMap` strata/zero-churn suppression, `azsSmoothHealth` CVar respect, `AZSKART` / `rainbow_road` HUD auto-hide, Mythic+ affix strip (`Bolstering`/`Sanguine`/`Explosive`), rune buff tooltips, player class-color health bar (`healthClassColor`), co-op Paragon/Account ranks, `Undo preset`, and `/riftdeck bench`.
  - **Goblin Vault Timeline Fix (`Modules/BossWatch.lua`)**: Fixed countdown freeze and pause snap-back by syncing elapsed time against `GetTime()` / `v.held` matching native `Vault.lua`.
  - **Royal Forged Gold Shortcut Icons & State Parity (`Modules/Guides.lua`)**: Replaced all 8 top-left shortcut icons (`hero`, `friends`, `menu`, `lfg`, `afk`, ornate `rift-mark`) with `128×128` sculpted gold BLP2 textures; unified OFF-state opacity (`.92`, hover `1.0`) and enlarged icon proportions (`28×28` / `32×32`).
  - **Redesigned Meter Skill Tooltip (Scheme A2) & HUD Art Polish**: Compact 85% single-total Hero Band + 2×2 left-rail KPI cards (`Crit`/`Max`/`Avg`/`Over`) with 1-decimal formatting; enlarged centered Wallet bar and skill rank badges; upgraded XP orb liquid/wave & bar endpoint art, pin enamel medallions, chat buttons, and Meta Spoils green upgrade halo.
- **v1.5.0 Tactical Expansion, 0.8.13 Parity & Engine Optimization**:
  - **Landscape Hybrid Settings Console (`840×420`)**: Rebuilt `/riftdeck` into a compact widescreen 5-tab console with persistent header quick actions (`HUD On/Off`, `Preview All`, `Unlock Frames`), gamepad navigation (`AZS_PAD`), and `Esc` support for modals and preview controls.
  - **Upgraded Edit Mode & Full-State Preview**: Movable floating Lock Dock (`Lock Frames`, `Preview All`, `Snap`) parked clear of boss bars, translucent cyan frame outlines with auto-flipping name pills, suppressed orphan movers for disabled modules, combat-safe drag guards, and one-click full-state preview.
  - **3D World-Space & Tactical Edge Relay Pins (`Modules/WorldPins.lua`)**: Offscreen prism-arrow edge relays seamlessly hand off to zero-lag 3D overhead markers onscreen, with 7 per-type toggles: `Downed Allies` (with crystal revive ring), `Active Bosses`, `Lair Guardians`, `Treasure Caches` (normal caches automatically desaturate when gold is insufficient and light up once affordable; boss/cursed chests stay full-color), `High-Value Ground Loot` (`AZS_BAGS` upgrade/set/starred sacks, edge-only), `Wing Portals` (`AZSGATE`, edge-only and auto-hidden for Endless floors), and `Teammate Pings`.
  - **Themed Goblin Treasury & Boss Watch (`Modules/BossWatch.lua`)**: Integrated Forged/Blade Goblin Treasury countdown bar (`AZSVAULT`) with custom crest directly into Boss Watch (masking native `AZSVaultTimer`), plus clickable `+N` guardian expansion and zero-GC pooled updates.
  - **Combat Meter 2.0, Mob Density & Beveled Run Bar (`CombatPanels.lua`)**: Added 5th `Taken` (`AZS_TAKEN`) tab and inward side-flyout teammate skill breakdown in `Party` tab; embedded a full **Mob Density** (`AZS_RUN.en / AZS_RUN.enm`) bar with icon, amber-to-crimson fill, and elite/guardian tooltip inside the Run Tracker; unified Endless countdown, Torghast floor readout, and Parkour height onto the beveled-glass Run bar.
  - **Co-op Voice HUD & Host Peer Latency (`Modules/UnitFrames.lua`)**: Docked themed voice controls above the player portrait (replacing native `AZSVoiceBar`), live speaking/mute badges on player & party portraits, Host per-guest `Direct/Relay ms` latency readouts, and right-click kick pass-through.
  - **Meta Spoils Vault (`Modules/MetaSpoils.lua`)**: Movable floating rift-crystal vault button + 15-slot paginated icon grid tracking permanent gear drops (`AZSLOOT`/`AZSBAGS`/`AZSENDLOOT`), custom layered equipment tooltips, 8 holiday currencies, victory chests, and run achievements.
  - **Optional Themed Combat Text (`Modules/CombatText.lua`)**: Off by default; switchable `Diablo Crystal Burst` (1.5× large crit amber pop + 8yd AoE clustering), `Arcade Fountain`, and `Zero-Clutter Dual Wings`.
  - **Azeroth Survivors Reborn 0.8.13 Compatibility & Performance**: Fixed `<33 FPS` combat text double-stepping, cached 3.3.5a nameplate children & roster versions, eliminated per-frame `FreeEdge` closures and 45° arrow UV bleed, added steady-state animation guards across all modules, and cleaned up dead BLP2 assets.
- **v1.4.1 Visual & Layout Polish**:
  - **Clean vector HUD frames**: Rebuilt Forged & Blade boss/guardian/unit health bar frames with transparent vector BLP2 artwork, dynamic resource-bar auto-hiding, enlarged readable unit typography, and tight boss-to-guardian spacing.
  - **Hi-res 3-layer crystal dash charge arcs**: Upgraded mount/dash ring charge arcs to a `5×5` (`204×204`/tile) 3-layer crystal prism stack with widened 12/6 o'clock gap and uncluttered `2/2` pill badge.
  - **Recalibrated default layout & 100% scale baseline**: Baked updated default HUD positions, `283×193` damage meter dimensions, and `100%` scale baselines.
- **v1.4.0 Tactical Upgrade**:
  - **Downed teammate compass & themed revive bar**: Compact directional arrow + distance badge beside downed party frames and animated dark-slate revive progress bar.
  - **21:9 ultrawide edge-hugging, global HUD scale & profile sharing**: Automatic side-panel edge snapping on `> 1.85` aspect monitors, `70%–140%` global HUD scale, `Default` / `Compact` / `21:9` presets, and checksum-verified `RD1|...` profile string export/import.
- **10-player party & raid frames**: Compact group bars with circular sculpted portrait rings, leader crown, debuff alerts, absorption shields, and downed-ally revive progress.
- **Slash commands**: `/riftdeck`, `/riftdeck edit`, `/riftdeck reset`, `/riftdeck theme <id>`, `/riftdeck on`, `/riftdeck off`.

## License

MIT

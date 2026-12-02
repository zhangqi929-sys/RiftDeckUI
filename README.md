# RiftDeck UI (v1.4.1)

RiftDeck UI is a combat HUD for **Azeroth Survivors Reborn** (WoW 3.3.5a client, `## Interface: 30300`). It supports English and Simplified Chinese (`enUS` / `zhCN`) automatically following the game's language setting.

## Screenshots

![Titan Astrolabe (brass) — Gilded bronze combat HUD in Blackwing Descent](docs/screenshots/theme-titan.jpg)
*Titan Astrolabe (`brass`) / 泰坦星穹 — 黑翼血环实战界面与鎏金古铜主题*

| Icecrown Runeforge (`black`) / 冰冠霜铁 | Voidwing Covenant (`dusk`) / 暗影裂隙 |
| :---: | :---: |
| ![Icecrown Runeforge (black)](docs/screenshots/theme-icecrown.jpg) | ![Voidwing Covenant (dusk)](docs/screenshots/theme-voidwing.jpg) |
| 巨龙之魂实战界面与战斗统计 | 冰冠堡垒实战界面、黑曜雕翼动作条与裂隙提示 |

| Jade Pavilion (`jade`) / 翠玉仙阁 | `/riftdeck` Settings (v1.3.1) / 界面设置 |
| :---: | :---: |
| ![Jade Pavilion (jade)](docs/screenshots/theme-jade.jpg) | ![RiftDeck UI Settings (v1.3.1)](docs/screenshots/settings-panel.jpg) |
| 温润青玉与鎏金云纹战斗界面 | 内置四套主题一键切换与框体解锁 |

## Install

- **In-game AddOns window**: Search and install **RiftDeck UI** once listed in the community catalog.
- **Manual install**: Extract the `RiftDeckUI` folder into `Interface/AddOns/` (so `Interface/AddOns/RiftDeckUI/RiftDeckUI.toc` exists). Keep the bundled `AzerothSurvivorsAPI` addon enabled, then `/reload` or restart the game and enter a run to see the HUD.

## Themes

Use `/riftdeck theme <id>` or open `/riftdeck` to switch between the four themes:
- **Titan Astrolabe / 泰坦星穹** (`brass` or `titan`): Forged antique gold, deep teal slate, and arcane astrolabe orb & rings.
- **Icecrown Runeforge / 冰冠霜铁** (`black` or `frost`): Compact low-profile saronite iron action bridge with frost-blue runes.
- **Voidwing Covenant / 暗影裂隙** (`dusk` or `void`): Gothic sculpted obsidian wings, central void glass orb, and keystone dash arch with recessed collar charge arcs.
- **Jade Pavilion / 翠玉仙阁** (`jade`): Imperial celadon jade, dark lacquer, antique gold cloud scrolls, and asymmetric 3+2 gear cabinet.

## Highlights

- **v1.4.1 Visual & Layout Polish**:
  - **Clean vector HUD frames**: Rebuilt Forged & Blade boss/guardian/unit health bar frames with transparent vector BLP2 artwork, dynamic resource-bar auto-hiding, enlarged readable unit typography, and tight boss-to-guardian spacing.
  - **Hi-res 3-layer crystal dash charge arcs**: Upgraded mount/dash ring charge arcs to a `5×5` (`204×204`/tile) 3-layer crystal prism stack (beveled body + pure-white specular ridge + tight outer halo + circular spark orb) with widened 12/6 o'clock gap and uncluttered `2/2` pill badge.
  - **Recalibrated default layout & 100% scale baseline**: Baked updated default HUD positions, `283×193` damage meter dimensions, and `100%` scale baselines (with seamless one-time migration for existing `v1.4.0` profiles).
- **v1.4.0 Tactical Upgrade**:
  - **Downed teammate compass**: Compact directional arrow + live distance badge (`64×22`) mounted beside downed party frames, with automatic screen-edge flip and minimap-offset (`Far`) fallback.
  - **Themed revive progress bar**: Replaces the built-in self-down / ally-revive progress bar with an animated, movable dark-slate frame (toggleable in Display settings).
  - **21:9 ultrawide edge-hugging & global HUD scale**: Side panels (`Stats`, `Party`, `Chat`, `Shortcuts`, `Tracker`, `Lairs`, `Meter`) automatically snap to left/right screen edges on `> 1.85` aspect-ratio monitors while keeping combat units centered; global `70%–140%` HUD scale slider scales everything proportionally except the settings window.
  - **Layout presets & profile sharing**: Built-in `Default` / `Compact` / `21:9` presets plus safe checksum-verified `RD1|...` profile string export/import.
  - **Compatibility & 10Hz GC cleanup**: Official `AZS_SetHudShown("localClock", false)` clock handoff, automatic `AZSWatchBar` replay bar avoidance, and zero-allocation pooled 10Hz refresh loops.
- **Azeroth Survivors Reborn 0.8.5 ready**: Goblin Treasury (`AZSVaultTimer`) dynamic anchoring, CPU hot-path optimization for `AddonCost.lua`, large-number compact formatting up to `1e33` (`Dc`), and 32-bit XP tooltip overflow fix.
- **10-player party & raid frames**: Compact group bars with circular sculpted portrait rings, leader crown, debuff alerts, absorption shields, and downed-ally revive progress.
- **Combat panels & meters**: 4-tab combat meter (`Damage` / `Boss` / `Heal` / `Party`), real-time character stats panel, boss/guardian bars, active deployments, and lair timers.
- **Slash commands**: `/riftdeck`, `/riftdeck edit`, `/riftdeck reset`, `/riftdeck theme <id>`, `/riftdeck on`, `/riftdeck off`.

## License

MIT

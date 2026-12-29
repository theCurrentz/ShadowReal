# Shadow Real

A WoW Forever (`Interface: 16001`) addon styled after **ShadowUI** to track **Tarnished Undermine Reals** so you never forget to loot one.

## Features

- **Unlooted Real Alerts**:
  - Alerts immediately when a Tarnished Undermine Real appears in an open loot window.
  - Escalates to a sticky warning (`REAL LEFT ON CORPSE!`) if you close a loot window without looting the Real (with a short grace check so fast auto-loot never flashes falsely).
  - Prompts after an eligible dungeon boss dies if you haven't looted its Real yet (auto-skips already-looted bosses and known 0-Real mini-bosses).
  - Brief confirmation toast when a Real is looted, plus cap / near-cap warnings.
  - Draggable banner (`/sreal lock`) with optional `SOUNDKIT` cues.
- **`/sreal` Rewards Shop**:
  - Full Pix Xizzix vendor catalog (Booty Bay, Stranglethorn Vale `/way 28.4 75.8`) — 38 items including Supply Crate, Trinkets, Cloaks, Rings, Epic Belts, and Relics.
  - Filters for Category, **My Class Only**, **Can Afford**, Sort (Category / Cost ↑ / Cost ↓), and live search.
  - Blizzard item tooltips on hover and Shift-click chat linking.
- **`/sreal` Dungeon Journal**:
  - Covers all 12 WoW Forever endgame dungeons and wings (including **Blackmaw Hold** and **Shaper's Terrace**).
  - Shows exact possible Reals **core**, **with bonus/optional bosses**, and **with rare spawns** (defaulting rares to 0 expected unless learned live).
  - Tracks daily boss lockouts (reset automatically via `C_DateAndTime.GetSecondsUntilDailyReset()`) and auto-learns exact boss Real worth if Blizzard hotfixes a drop count.
  - Click any boss row to manually toggle its looted-today status.

## Slash Commands

- `/sreal` (or `/shadowreal`) — toggle the window
- `/sreal rewards` — open Rewards Shop tab
- `/sreal dungeons` — open Dungeon Journal tab
- `/sreal options` — open Alerts & Options tab
- `/sreal test` — preview all alert states
- `/sreal lock` — unlock/lock the alert banner for dragging
- `/sreal dismiss` — dismiss the active alert
- `/sreal way` — place a Booty Bay map pin on Pix Xizzix
- `/sreal status` — print Real balance, reset time, and daily totals
- `/sreal probe` — print Forever API capability probe
- `/sreal reset` / `/sreal resettoday` — reset settings or today's checklist

## Development

```bash
lua tests/logic_spec.lua
```

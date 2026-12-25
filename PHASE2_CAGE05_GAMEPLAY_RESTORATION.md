# PHASE 2 — CAGE05 GAMEPLAY RESTORATION

**Project:** `C:/Users/EDUKULLA DEEKSHITH/AntigravityProjects/hi`  
**Phase Verdict:** **PASS**

## 1. Changes Made
- **Modified File:** `Game/Cage05/Cage05.gd`
  1. `_restore_saved_stage_if_any()` (lines 194–209): Added explicit completed-cage replay handling — when `GameState.cage05_completed` is `true`, calls `GameState.reset_cage5_for_replay(false)` and restores `spear_pickup._set_available(true)` instead of falling through to `if GameState.cage05_bow_purchased:` and skipping the Spear, Target, and Bow Shop.
  2. `_teleport_into_forest_immediate()` & `_on_bow_package_purchased()`: Moved `_spawn_dragon_in_forest()` so the Dragon spawns when entering `FOREST_COMBAT` (either after purchasing a bow package or on mid-run checkpoint resume), preventing Dragon attacks while `BowShopDashboard` is open.

## 2. Tests Executed (`task-7248`, exit code `0`)
| Test | Expected | Actual | Status |
|---|---|---|---|
| Completed-save replay (`cage05_completed=true, bow=true, dragon=true`) | Starts in `CHAMBER_EXPLORE` (`0`), Spear & Target visible | `state: 0, sp_vis: true, tt_vis: true, shop_vis: false` | **PASS** |
| Spear pickup → Throw → Hit `TeleportTarget` → `BowShopDashboard` | `SPEAR_EQUIPPED` → `FOREST_SHOP` (`3`), `shop_vis: true`, 3 packages | `picked: true, state: 3, tt_triggered: true, shop_vis: true, pkgs: 3` | **PASS** |
| Purchase `bow_10` (-200) & Dragon 4–5 arrow combat | `credits: 1150`, Dragon HP `300→210→129→39→0`, `DRAGON_DEFEATED` (`5`) | `bought: true, credits_after_buy: 1150, dragon_hps: [300, 210, 129, 39, 0], dead: true, state: 5` | **PASS** |
| Mid-run checkpoint resume (`completed=false, bow=true, arrows=7`) | Resumes in `FOREST_COMBAT` (`4`) with `has_bow: true`, `7` arrows | `state: 4, has_bow: true, arrows: 7, dragon_vis: true` | **PASS** |

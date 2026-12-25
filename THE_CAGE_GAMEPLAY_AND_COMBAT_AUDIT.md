# THE CAGE — GAMEPLAY, EPISODE & COMBAT AUDIT

**Engine:** Godot `4.7.2.stable` Forward+ Vulkan | **Evidence:** `task-6875`, `task-6834`, `task-6680`, `task-6681`

---

## 1. Episode-by-Episode Gameplay Classification

| Episode | Core Mechanics & Exit | Combat / AI | Checkpoints / Death / Retry | Result |
|---|---|---|---|---|
| **Cage 01 — The Chamber** | Holo-console `[E]` → Door opens → `ExitZone` | None | N/A | **PASS** |
| **Cage 02 — The Darkness** | Flashlight `[F]`, randomized `FloorClue`, `KeypadUI` → `ExitZone` | None | N/A | **PASS** |
| **Cage 03 — The Phosphor** | 5s/2s light cycle, `SymbolMark` + `ReferencePlaque`, `KeypadUI` → `ExitZone` | None | N/A | **PASS** |
| **Cage 04 — Crimson Nightmare** | 3-Zombie Arena, `ElectricalRoom` wire panel, Hammer + `DestructibleBox` (3 hits → `8416`), `KeypadUI` → `ExitZone` | `CombatRig` + `Zombie.gd` (`100 -> 65` verified `task-6875`), `ChallengeFailOverlay` retry | Mid-cage state saved in `GameState`, but **wiped** if player returns to Dashboard and re-enters (`prepare_cage_entry(4)`). | **PASS** (minor checkpoint risk) |
| **Cage 05 — The Dragon** | Spear pickup/throw → Forest teleport → `BowShopDashboard` → Dragon boss → Base exit + Observatory passage | Restored `Dragon.gd` (`300 HP`, 4 full-draw or 5 medium-draw arrows, `task-6834`), Bow 2-bone IK (`task-6680`), Spear (`SPEAR_OK=true`) | `player_fallen` recovers at forest edge with full HP; mid-cage state wiped on Dashboard re-entry (`prepare_cage_entry(5)`). | **PASS** |
| **Cage 06 — THE LOCKDOWN** | Awakening cot → Fuse + 240V Breakers + Generator (3/3) + Security Card → Exit Reader → `Subject006Reveal` | `LockdownCreatureAI` (`PATROL`/`HEAR_NOISE`/`INVESTIGATE`/`CHASE`/`SEARCH`), Locker hiding | **FAIL:** `_on_retry_pressed()` without a checkpoint leaves `fuse_inserted`/`breakers_routed`/`generator_started`/`inventory` dirty (`EDGE_C06_RETRY_NO_CHK_FUSE_STILL_TRUE=true` in `task-6875`). Broken anims `"CrouchIdle"` & `"Pickup"`. | **FAIL** |
| **Cage 07 — THE COPY** | 3 Experiment Records → Shutdown Lever → `SecurityCamEnding` | `CopyAI` mimicry/stalking, Locker hiding | `CopySaveService` checkpoint & retry | **RISK / FAIL** (minor: broken anim `"Pickup"`; `PlayerController` ESC race on modals). |

---

## 2. Player, Enemy & Combat Deep-Dive

1. **Cage 04 Zombie Combat (`Game/Cage04/Zombie.gd`, `CombatRig.gd`):**
   - `Zombie.take_damage(35)` reduced HP `100 -> 65` once cleanly (`task-6875`).
   - Three variants (`NORMAL`, `FAST`, `HEAVY`) with distinct speeds (`3.1`, `4.6`, `2.2`), attack damages (`12`, `10`, `15`), and cooldowns (`1.35`, `0.95`, `1.7`).
2. **Cage 05 Dragon Combat (`Game/Cage05/Dragon.gd`, `ArrowProjectile.gd`):**
   - **Historical Regression Identified & Previously Fixed:** A misplaced `func _spawn_dragon_ember_burst(...)` definition inside `_trigger_death()` caused the first arrow hit to disable hurtboxes and emit `died.emit()` at `210/300 HP`.
   - **Current Verified State (`task-6834`):** `MAX_HP = 300`, 5 medium-draw (`68` dmg) or 4 full-draw (`90` dmg) arrows defeat the Dragon cleanly while preserving ember VFX.
   - **Bow Animation (`ProtagonistRig.gd`, `task-6680`):** Continuous recurve bow geometry + 2-bone analytical IK keeps right hand within `0.026–0.036 m` of the nock across raise, draw, hold, and pitch aim.
3. **Player Health Consistency:**
   - **RISK:** Player health is implemented per-episode (`GameState.cage04_health`, `Cage05._player_hp`, instant-catch death in Cage 06 & Cage 07) rather than a unified player health component, which is intentional per episode design but inconsistent if future shared HUD/healing is added.

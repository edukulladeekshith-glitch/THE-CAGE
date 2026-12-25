# THE CAGE — FINAL RELEASE READINESS VERIFICATION REPORT

**Project:** `C:/Users/EDUKULLA DEEKSHITH/AntigravityProjects/hi`  
**Engine:** Godot `4.7.2.stable.official.ed1daf0bf` (Vulkan 1.3.295, Forward+, Qualcomm Adreno X1-45 GPU)  
**Verification Mode:** Read-Only — zero project source files, scenes, assets, or production saves modified  
**Verdict:** **CONDITIONALLY READY** (PC QA / Staging Ready; Android Release Blocked pending export preset & physical device testing)

---

## 1. Completed Stabilization Repairs Verification

All targeted Phase 1–4 stabilization repairs were verified in isolated Godot `4.7.2.stable` runtime runs (`--user-data-dir` isolation, exit code `0`):

| Repair Area | Verification Run | Observed Evidence | Status |
|---|---|---|---|
| **Single-authority ESC & Pause Menu (Cages 01–07)** | `task-6945` | `CAGE_01..07_ESC` all transitioned `[false, true, false]` for `paused` & `pause_open`; `overlay_cnt=[1, 1]`; `mouse_mode_after_unpause=2` (`MOUSE_MODE_CAPTURED`) | **PASS** |
| **Pause Menu Buttons (Resume, Settings, Dashboard)** | `task-6945` | `BTN_RESUME`, `BTN_SETTINGS`, `BTN_DASHBOARD` all verified functional without duplicate overlays or stale pause state | **PASS** |
| **Restart Confirmation & Cancellation** | `task-6945` | `BTN_RESTART={ "had_confirm_dialog": true, "cancel_kept_paused": true, "restarted_on_confirm": true, "paused_after_restart": false, "esc_after_restart_ok": true }` | **PASS** |
| **Cage 06 Modal ESC Behaviour** | `task-6945` | `C06_MODAL_ESC={ "doc_closed": true, "paused": false, "pause_open": false }` — ESC closes open modal without opening pause menu | **PASS** |
| **Shared `ProtagonistRig` Bow/Combat Regression** | `task-6980` | `SHARED_RIG_REGRESSION={ "bow_vis_idle": false, "bow_vis_after": false, "state_info": { "state": "Combat", "clip": "Punch_Jab" } }` — bow remains hidden outside Cage 05 and boxing punch clip plays cleanly | **PASS** |
| **Completion Reward Cancellation** | `task-7003` | `EP_01={ "door_open": true, "credits": 150, "cancel_stayed": true }` — Cancel closes overlay without proceeding or duplicating rewards | **PASS** |
| **Cage 06 Checkpoint & No-Checkpoint Retry** | `task-7003` | `EP_06={ "no_chk_reset": true, "chk_restored": true, "credits": 950, "next_to_c7": true }` | **PASS** |

---

## 2. Seven-Episode Gameplay Acceptance (`task-7003`, `scratch/_verify_release_1.gd`)

All seven episodes were exercised in isolated runtime (`--user-data-dir`, exit code `0`):

| Episode | Gameplay & Combat Verification | Credits After Claim | Transition / Outcome | Status |
|---|---|---|---|---|
| **Cage 01** | Scene init, door open (`door_open: true`), completion overlay, cancel stays on scene (`cancel_stayed: true`), manual claim (+50) | `150` | Proceeds to Cage 02 | **PASS** |
| **Cage 02** | Scene init, exit door unlocked (`door_unlocked: true`), manual claim (+100) | `250` | Proceeds to Cage 03 | **PASS** |
| **Cage 03** | Scene init, exit door unlocked (`door_unlocked: true`), manual claim (+150) | `400` | Proceeds to Cage 04 | **PASS** |
| **Cage 04** | Zombie combat hit registration (`z_dmg: [100, 65]`), completion, manual claim (+200) | `600` | `next_to_c5: true` | **PASS** |
| **Cage 05** | Bow purchase (`-200` for `bow_10`), Spear equip (`spear: true`), 4-5 arrow Dragon combat (`dragon_hps: [300, 210, 129, 39, 0]`), manual claim (+250) | `650` | `next_to_c6: true` | **PASS** |
| **Cage 06** | No-checkpoint reset (`no_chk_reset: true`), checkpoint restore (`chk_restored: true`), modal ESC handling, completion, manual claim (+300) | `950` | `next_to_c7: true` | **PASS** |
| **Cage 07** | Copy AI valid (`copy_ai_valid: true`), manual claim (+400), duplicate claim blocked (`dup_claim: 0`) | `1350` | Complete | **PASS** |

---

## 3. Transition & Pause/Restart Matrix

| Flow | Result | Notes |
|---|---|---|
| `Cage 01` → `Cage 02` | **PASS** | Verified in `task-7003` |
| `Cage 02` → `Cage 03` | **PASS** | Verified in `task-7003` |
| `Cage 03` → `Cage 04` | **PASS** | Verified in `task-7003` |
| `Cage 04` → `Cage 05` | **PASS** | Verified in `task-7003` (`next_to_c5: true`). Note: 2 non-fatal `ERROR: Lambda capture at index 0 was freed. Passed "null" instead.` logged during transition |
| `Cage 05` → `Cage 06` | **PASS** | Verified in `task-7003` (`next_to_c6: true`) |
| `Cage 06` → `Cage 07` | **PASS** | Verified in `task-7003` (`next_to_c7: true`) |
| `Pause` → `Resume` / `Settings` / `Restart` / `Dashboard` (Cages 01–07) | **PASS** | Verified across all 7 cages in `task-6945` |

---

## 4. 1920×1080 Performance, Memory & VRAM (`task-7004`, `scratch/_verify_release_2.gd`)

Measured at `1920×1080` on Qualcomm Adreno X1-45 (Vulkan Forward+, exit code `0`):

| Scene | Avg FPS | 1% Low FPS | CPU (ms) | GPU (ms) | VRAM (MB) | Static Mem (MB) | Nodes | Orphans |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `MainDashboard` | **90.1** | 77.3 | 0.48 | 10.19 | 185.7 | 201.0 | 352 | 0 |
| `Cage01` | **72.1** | 62.4 | 0.59 | 12.80 | 207.7 | 203.7 | 349 | 0 |
| `Cage02` | **89.9** | 74.8 | 0.52 | 10.26 | 208.7 | 205.6 | 407 | 0 |
| `Cage03` | **66.7** | 59.9 | 0.86 | 13.94 | 250.0 | 212.6 | 688 | 0 |
| `Cage04` | **68.9** | 54.3 | 0.67 | 13.36 | 227.1 | 216.8 | 644 | 0 |
| `Cage05` | **71.6** | 58.6 | 1.49 | 12.89 | 318.4 | 240.0 | 889 | 0 |
| `Cage06` | **77.9** | 61.5 | 1.56 | 11.75 | 786.7 | 242.4 | 692 | 0 |
| `Cage07` | **71.2** | 54.7 | 1.27 | 11.83 | 794.8 | 245.3 | 713 | 0 |

- All 8 scenes exceed the **60 FPS** average target (`66.7`–`90.1 FPS`) at `1920×1080` with **0 orphan nodes** reported across every scene.
- `Cage06` and `Cage07` consume `~787–795 MB` VRAM (significantly higher than `Cage01–05` at `~208–318 MB`).

---

## 5. Texture RID Leak Investigation

- **`ud_rid_probe` (`MainDashboard`, `--quit-after 5`, exit code `0`):** Exited cleanly with **0** leaked Texture RIDs, proving `MainDashboard` and `GameState` do not leak Texture RIDs on startup/teardown.
- **`task-6945`, `task-7003`, `task-7004` (which load Cages 01–07):** Printed `WARNING: 7 RIDs of type "Texture" were leaked. at: finalize (servers/rendering/rendering_device.cpp:8900)` on process exit.
- **Impact:** Non-fatal process-teardown warning originating from gameplay episodes/procedural textures; `0` orphan `Node`s remain at runtime.

---

## 6. Save & Reward Integrity

- Fresh session starts with `100` credits.
- Manual claiming progression verified end-to-end: `100` → `150` (`+50` C1) → `250` (`+100` C2) → `400` (`+150` C3) → `600` (`+200` C4) → `400` (`-200` bow purchase in C5) → `650` (`+250` C5) → `950` (`+300` C6) → `1350` (`+400` C7).
- Duplicate claim prevention verified (`dup_claim: 0`).
- Production `user://` save data was not touched; all tests ran with isolated `--user-data-dir`.

---

## 7. Android Status

- **Status:** **NOT TESTED**
- **Blockers:** `export_presets.cfg` is absent from the project root and `ADB_NOT_INSTALLED` on the verification host. Mobile touchscreen behaviour and 30 FPS Android target cannot be claimed as verified without an Android export preset and physical Android device or emulator run.

---

## 8. Remaining Defects & Limitations

1. **Android Export & Device Testing Missing (Release Blocker for Android):** `export_presets.cfg` missing; `adb` unavailable.
2. **Non-fatal Lambda Freed Errors (`task-7003`):** Two `ERROR: Lambda capture at index 0 was freed. Passed "null" instead.` messages occurred during the `Cage 04 → Cage 05` scene transition.
3. **Teardown Texture RID Warning (`task-6945`, `task-7003`, `task-7004`):** `WARNING: 7 RIDs of type "Texture" were leaked.` on exit after loading gameplay episodes.
4. **1% Low Variance on Heavy Scenes (`task-7004`):** `Cage04` (`54.3 FPS`), `Cage07` (`54.7 FPS`), `Cage05` (`58.6 FPS`), and `Cage03` (`59.9 FPS`) have 1% lows slightly below `60 FPS` despite `66.7–71.6 FPS` averages.
5. **High VRAM Footprint in Cages 06–07 (`task-7004`):** `786.7 MB` (`Cage06`) and `794.8 MB` (`Cage07`) may constrain low-VRAM Android devices.

---

## 9. Final Verdict

**CONDITIONALLY READY**
- **PC (Windows Forward+):** Ready for staging/QA — all 7 episodes, transitions, ESC/pause/modal/restart flows, save/reward progression, and `60+ FPS` average performance at `1920×1080` are verified.
- **Android:** **NOT READY / NOT TESTED** until `export_presets.cfg` is configured and physical device/emulator testing is executed.

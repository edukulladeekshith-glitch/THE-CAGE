# THE CAGE — COMPLETE PROJECT ARCHITECTURE & SYSTEM AUDIT

**Project:** THE CAGE (`C:\Users\EDUKULLA DEEKSHITH\AntigravityProjects\hi`)  
**Engine:** Godot `4.7.2.stable.official` Forward+ Vulkan (Qualcomm Adreno X1-45 GPU)  
**Audit Mode:** Read-only (`--user-data-dir` isolated; zero project files or real saves modified).

---

## 1. Project Entry Points & Autoloads

| Component | Path | Role | Status |
|---|---|---|---|
| **Main Scene** | `project.godot` → `res://UI/MainDashboard.tscn` | Lobby, Character Showcase, Episode Selector, Vault | **RISK** (`GameState._ready()` calls `call_deferred("open_dashboard")` which reloads `MainDashboard.tscn` a second time on boot and hijacks `--scene` launches). |
| **Autoload** | `Scripts/Core/GameState.gd` | Global state, save/load, coin economy, unlocks, mobile context, input actions | **PASS** (economy/unlocks) / **FAIL** (double-boot `open_dashboard()`, `prepare_cage_entry()` wipes C4/C5 mid-cage state). |
| **Global Pause / Touch** | `UI/MobileControls.tscn` / `UI/MobileControls.gd` | Mounted as child of `GameState`; handles ESC pause overlay, touch HUD, Settings, Return to Dashboard, Restart | **FAIL** (missing Restart confirmation dialog; `KEY_ESCAPE` overlap with `PlayerController.gd`). |
| **Player Controller** | `Scripts/Core/PlayerController.tscn` / `PlayerController.gd` | Shared 3rd/1st person `CharacterBody3D` across Cages 01–07 | **FAIL** (duplicate `KEY_ESCAPE` handler at L402–407 without `set_input_as_handled()`; no FPP bow viewmodel). |
| **Protagonist Rig** | `Scripts/Core/ProtagonistRig.tscn` / `ProtagonistRig.gd` | Shared skeleton, `AnimationTree`, `BoneAttachment3D` mounts, procedural aim/bow IK | **PASS** (bow geometry & IK repaired; shared-rig regression passed in `task-6681`). |

---

## 2. Episode Controllers & Systems

| Episode | Controller | Auxiliary Systems | Status |
|---|---|---|---|
| **Cage 01 — The Chamber** | `Game/Cage01/Cage01.gd` | Holographic console shader, blast door `AnimationPlayer`, `CompletionRewardOverlay` | **PASS** (minor: duplicate `_ensure_key_action()`, missing `set_input_as_handled()` on `interact`). |
| **Cage 02 — The Darkness** | `Game/Cage02/Cage02.gd` | `KeypadUI`, `ClueUI`, `LightPanel`, randomized `FloorClue` | **PASS**. |
| **Cage 03 — The Phosphor** | `Game/Cage03/Cage03.gd` | `Cage03Environment.gd`, `SymbolMark`, 5s/2s blackout cycle, `KeypadUI`, `ClueUI` | **PASS**. |
| **Cage 04 — Crimson Nightmare** | `Game/Cage04/Cage04.gd` | `CombatRig.gd`, `ZombieArena.gd`, `Zombie.gd`, `ElectricalRoom.gd`, `WirePanelUI.gd`, `DestructibleBox.gd` | **PASS** (minor: `prepare_cage_entry(4)` wipes mid-cage progress on Dashboard re-entry). |
| **Cage 05 — The Dragon** | `Game/Cage05/Cage05.gd` | `Dragon.gd`, `ArrowProjectile.gd`, `BowShopDashboard.gd`, `Spear.gd`, `SpearPickup.gd`, `TeleportTarget.gd`, `ForestRegion.gd`, `ForestVisuals.gd`, `ForestMaterials.gd`, `GateMechanism.gd` | **PASS** (Dragon 4–5 arrow balance & ember VFX verified `task-6834`; bow IK verified `task-6680`). |
| **Cage 06 — THE LOCKDOWN** | `Game/Cage06/LockdownEpisodeController.gd` | `FacilityWorldBuilder.gd`, `LockdownCreatureAI.gd`, `EpisodeSaveService.gd`, `LockdownInventory.gd`, `BreakerPanelUI.gd`, `GeneratorTaskUI.gd`, `Subject006Reveal.gd`, `LockdownHUD.gd`, `LockdownClueUI.gd` | **FAIL** (broken clip names `"CrouchIdle"` & `"Pickup"`; `_on_retry_pressed()` without checkpoint keeps mid-run state dirty; `ESC` does not close in-game modals). |
| **Cage 07 — THE COPY** | `Game/Cage07/Cage07.gd` | `CopyFacilityBuilder.gd`, `CopyAI.gd`, `CopySaveService.gd`, `SecurityCamEnding.gd`, `CopyHUD.gd`, `CopyClueUI.gd` | **FAIL** (broken clip name `"Pickup"`; `PlayerController` `KEY_ESCAPE` toggles mouse mode before `Cage07._unhandled_input` closes modals). |

---

## 3. Orphaned / Unused / Duplicate Scripts

- **`Scripts/Audio/HorrorAudioManager.gd`** (1 ref — self only): **RISK / UNUSED** — created for shared horror audio but never wired into episodes.
- **`Scripts/Visuals/HorrorVisualLibrary.gd`** (1 ref — self only): **RISK / UNUSED** — never referenced by any episode.
- **`UI/NewGameButton.gd`** (1 ref — self only): **RISK / UNUSED** — legacy button script after New Game UI removal.
- **`Scripts/Narrative/SubjectDossierData.gd`** (2 refs): **RISK** — check integration with `Subject006Reveal.gd`.
- **Duplicate Input Helpers:** `Cage01._ensure_key_action()` duplicates `GameState.ensure_input_actions()`.
- **Duplicate Scene Transition Paths:** `SceneTransition.go()` (threaded + fade), `GameState.transition_to_scene()` (`call_deferred` `change_scene_to_file`), `GameState.open_dashboard()` (`change_scene_to_packed`), and `MobileControls` (`get_tree().change_scene_to_file` directly).

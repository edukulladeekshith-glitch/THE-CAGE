# PLAYER PROFILE SYSTEM — IMPLEMENTATION

**Project:** `C:/Users/EDUKULLA DEEKSHITH/AntigravityProjects/hi`  
**Engine:** Godot `4.7.2.stable.official.ed1daf0bf` (Forward+)

---

## 1. Architecture Overview

- **`Scripts/Core/ProfileManager.gd` (`class_name ProfileManager`):**
  - Manages `user://profiles/profiles_index.json` and per-profile directories (`user://profiles/profile_001/`, `profile_002/`, ...).
  - Each profile directory stores:
    - `profile.json` (ID, username, timestamps, `current_episode`, `progress_pct`, `coins`)
    - `progress.save` (bound to `GameState.save_file_path`)
    - `inventory.save` (synced inventory/cosmetics/weapon flags)
    - `cage06_checkpoint.json` & `cage07_checkpoint.json`
  - Enforces non-empty usernames, <= 24 characters, and case-insensitive uniqueness (`validate_username`).
  - Handles missing or corrupted `profile.json` / `progress.save` without crashing or loading another profile's data.

- **`Scripts/Core/GameState.gd`:**
  - Added `active_profile_id`, `active_profile_username`, `profile_changed` signal, `activate_profile(profile_id)`, `new_game_for_active_profile()`, `open_profile_selection()`, `get_active_profile_cage06_save_path()`, `get_active_profile_cage07_save_path()`.
  - `activate_profile()` always resets in-memory state (`reset_progress(false)`) before loading the target profile's `progress.save`, preventing any cross-profile state bleed.
  - `save_progress()` syncs `profile.json` and `inventory.save` via `ProfileManager.sync_profile_snapshot()`.

- **`Game/Cage06/Core/EpisodeSaveService.gd` & `Game/Cage07/CopySaveService.gd`:**
  - Routed `get_save_path()` / `_save_path()` through `GameState.get_active_profile_cage06_save_path()` / `get_active_profile_cage07_save_path()` when environment overrides are unset.

- **`UI/ProfileSelection.tscn` & `UI/ProfileSelection.gd`:**
  - Set as `run/main_scene` in `project.godot` (`F5` entry point).
  - Provides profile cards (username, current episode, completion %, coins), Create New Profile, Rename, Delete (with confirmation), Continue Game, New Game (with confirmation), Import Legacy Save, and Quit.

- **`UI/MainDashboard.gd`:**
  - Added `SwitchProfileButton` (`PROFILE: <username>`) in `LeftNavVBox` to return to `ProfileSelection.tscn`.

## 2. F5 vs F6 Behaviour
- **F5 (Full Launch):** Launches `res://UI/ProfileSelection.tscn` → user selects/creates a profile → `GameState.activate_profile(id)` loads isolated save → enters `res://UI/MainDashboard.tscn`.
- **F6 (Current Scene Testing):** When launching an individual episode scene directly (e.g. `Game/Cage05/Main.tscn`), `GameState._ready()` checks `THE_CAGE_SAVE_PATH` env var first; otherwise binds to `last_active_id` from `profiles_index.json` if available, or initializes clean in-memory defaults (`reset_progress(false)`) without touching any profile's save. To test a specific profile in F6, select it once in `ProfileSelection` (sets `last_active_id`) or set `THE_CAGE_SAVE_PATH`.

## 3. Modified & Created Files
- **Created:** `Scripts/Core/ProfileManager.gd`, `UI/ProfileSelection.tscn`, `UI/ProfileSelection.gd`
- **Modified:** `Scripts/Core/GameState.gd`, `Game/Cage06/Core/EpisodeSaveService.gd`, `Game/Cage07/CopySaveService.gd`, `UI/MainDashboard.gd`, `project.godot`

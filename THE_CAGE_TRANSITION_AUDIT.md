# THE CAGE — SCENE TRANSITION & INPUT AUDIT

**Engine:** Godot `4.7.2.stable` Forward+ Vulkan | **Evidence:** `task-6757`, `task-6758`, `task-6875`

---

## 1. Scene Transition Matrix (5x Repeated Tests in `task-6875` & `task-6758`)

| Transition | Repetitions | Destination / State Verified | Result | Notes / Bugs |
|---|---:|---|---|---|
| **Dashboard → Cage 01** | 5 / 5 | `res://Game/Cage01/Main.tscn`, `paused=false`, `pause_open=false`, `orphans=0` | **PASS** | Uses `SceneTransition.go()`. |
| **Cage 04 → Cage 05** | 5 / 5 | `res://Game/Cage05/Main.tscn`, `+200` coins (`400->600`), `c4_freed=true`, `cam_mode="mode_a"`, `c5_input_locked=false`, `mouse_mode=2` | **PASS** | Verified in both `task-6758` and `task-6875`. |
| **Cage 05 → Cage 06** | 5 / 5 | `res://Game/Cage06/Main.tscn`, `paused=false`, `pause_open=false`, `orphans=0` | **PASS** | — |
| **Cage 06 → Cage 07** | 5 / 5 | `res://Game/Cage07/Main.tscn`, `paused=false`, `pause_open=false`, `orphans=0` | **PASS** | — |
| **Cage 07 → Final Completion** | 1 / 1 | `CompletionRewardOverlay.show_completion(7, CAGE07_SCENE, "", ...)` hides `Continue_Button`, shows `Final_Label` | **PASS** | — |
| **Dashboard Direct Launch (Cage 05)** | 1 / 1 | `res://Game/Cage05/Main.tscn`, `paused=false`, `pause_open=false` | **PASS** | — |
| **Cage → Pause → Resume** | 7 / 7 cages | `paused: false->true->false`, `overlay_cnt: 1`, `mouse_mode: 2` | **PASS** | — |
| **Cage → Pause Settings → Back** | 1 / 1 | `SettingsBox` opens once; ESC returns to Pause main box | **PASS** | — |
| **Cage → Return to Dashboard (Cancel / Confirm)** | 1 / 1 | Cancel keeps paused in Cage 04; Confirm returns to `MainDashboard.tscn`, `paused=false` | **PASS** | Bypasses `SceneTransition.go()` / `GameState.is_transitioning`. |
| **Cage → Restart Cage** | 1 / 1 | Reloads current cage, `paused=false`, ESC works after restart | **FAIL** | **No confirmation dialog** (`had_confirm_dialog=false`, `restarted_immediately=true`). |
| **CompletionOverlay → Cancel** | 1 / 1 | `EDGE_COMPLETION_CANCEL_SCENE=res://UI/MainDashboard.tscn` | **FAIL** | `_on_cancel_pressed()` calls `_restore_scene_after_cancel()` AND `GameState.open_dashboard()` immediately, kicking player out of the cage instead of staying, and bypasses `is_transitioning`. |
| **Direct `--scene` Launch** | Code audit | `GameState._ready()` calls `call_deferred("open_dashboard")` | **FAIL** | Overwrites any direct `--scene` launch with `MainDashboard.tscn` and double-loads Dashboard on normal boot. |

---

## 2. Input & UI Audit

| Input / Control | Scope | Classification | Observed Behaviour & Root Cause |
|---|---|---|---|
| **ESC Key (Gameplay Pause/Unpause)** | Cages 01–07 + 5x rapid | **PASS (Functional) / FAIL (Architecture)** | Pause/unpause works (`task-6757`), **but** `PlayerController._unhandled_input()` (L402–407) also handles `KEY_ESCAPE` without `set_input_as_handled()`, causing both `PlayerController` and `MobileControls` to process the same ESC event. |
| **ESC Key (In-Game Modals)** | Cage 06 & Cage 07 | **FAIL** | In Cage 06, `LockdownEpisodeController._unhandled_input` ignores `KEY_ESCAPE` when `doc_panel`/`breaker_ui`/`gen_ui` are open, so ESC opens PauseOverlay on top of the modal. In Cage 07, `PlayerController` runs before `Cage07` and toggles `mouse_mode` on ESC. |
| **ESC Key (Dashboard & Settings)** | `MainDashboard`, `Settings` | **PASS** | Does not trigger pause overlay (`pause_open=false`). |
| **Android Back (`NOTIFICATION_WM_GO_BACK_REQUEST`)** | `MobileControls.gd:730` | **NOT TESTED** | Implemented via `_handle_back_navigation()`, requires physical Android device/emulator (`ADB_NOT_INSTALLED`). |
| **Touchscreen Joystick & Touch Look** | `MobileControls.gd` | **NOT TESTED** | Requires physical touch device (`ADB_NOT_INSTALLED`). |
| **Pause Buttons (`focus_mode`)** | `MobileControls.gd` | **PASS** | All pause buttons use `Control.FOCUS_NONE` and single `pressed` connections; no Space/Enter accidental activation. |

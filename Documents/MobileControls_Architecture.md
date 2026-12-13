# THE CAGE — Global Mobile Control Architecture

## Overview
All touchscreen controls across THE CAGE are powered by a single shared overlay (`res://UI/MobileControls.tscn` + `res://UI/MobileControls.gd`) mounted once by the `GameState` autoload (`res://Scripts/Core/GameState.gd`). Individual cages must never create duplicate joysticks or custom touch HUDs.

## Shared Components
- **`Scripts/Core/GameState.gd`**:
  - `configure_mobile_controls(config: Dictionary)` — configures active cage/context visibility (`gameplay_active`, `interact_visible`, `interact_label`, `interact_highlighted`, `flashlight_visible`, `flashlight_on`, `combat_visible`, `custom_actions`).
  - `set_mobile_interact_state(visible_now, label_text, highlighted)` — updates the contextual `[E]` button label/highlight in real time.
  - `set_mobile_gameplay_active(active: bool)` — automatically hides touch controls and releases held actions/joystick when modals, keypads, clues, wire panels, or completion screens open.
  - `get_combined_move_vector(combat_override_asd: bool)` — merges desktop keyboard movement with the virtual joystick (`virtual_move_vector`).
  - `consume_touch_look_delta()` — consumes accumulated touch-drag look deltas scaled by `touch_look_sensitivity`.
  - `mobile_action_triggered(action_name: String)` / `is_mobile_action_held(action_name: String)` — unified debounced tap & hold dispatch.
- **`Scripts/Core/PlayerController.gd`**:
  - Automatically consumes combined movement, touch look rotation, and `toggle_flashlight` mobile actions.
- **`UI/MobileControls.tscn` / `UI/MobileControls.gd`**:
  - Left virtual joystick (multi-touch `finger_index` tracked, 16% radial dead-zone).
  - Right touch-look region (`x >= 42%` outside action buttons, multi-touch simultaneous with joystick + buttons).
  - Safe-area padding (`DisplayServer.get_display_safe_area()`) adapting dynamically to landscape resolutions & notches.
  - Sensitivity bar (`0.6x` – `2.0x`) at top-center; `[M]` toggles desktop preview mode (`force_on` / `force_off`) while touch input auto-activates `touch_detected`.

## Configuring Cage 5 and Future Cages
1. **Standard exploration/puzzle cage (like Cages 2–3):**
```gdscript
GameState.configure_mobile_controls({
	"cage": 5,
	"gameplay_active": true,
	"interact_visible": true,
	"interact_label": "USE",
	"interact_highlighted": false,
	"flashlight_visible": true,
	"flashlight_on": false,
	"combat_visible": false,
	"custom_actions": [],
})
GameState.mobile_action_triggered.connect(_on_mobile_action_triggered)
```
2. **Dynamic cage-specific buttons (e.g., Aim, Throw, Crouch, Reload):**
Pass up to 4 entries in `"custom_actions"` without modifying `MobileControls.gd`:
```gdscript
GameState.configure_mobile_controls({
	"cage": 5,
	"gameplay_active": true,
	"interact_visible": true,
	"flashlight_visible": true,
	"combat_visible": false,
	"custom_actions": [
		{"id": "aim", "label": "AIM\nHOLD", "hold": true, "color": Color(0.95, 0.72, 0.25)},
		{"id": "throw", "label": "THROW", "hold": false, "color": Color(0.92, 0.28, 0.36)},
	],
})
```
Listen for tap actions in `mobile_action_triggered` (`action_name == "throw"`) and read hold state via `GameState.is_mobile_action_held("aim")`.
3. **Always disable touch overlay during modal dialogs / cutscenes:**
Call `GameState.set_mobile_gameplay_active(false)` whenever any UI modal or completion overlay opens, and `true` when gameplay resumes.

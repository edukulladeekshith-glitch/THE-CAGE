# PLAYER PROFILE SYSTEM — LEGACY SAVE MIGRATION

## 1. Pre-Implementation Backup
- Existing `user://` data (`%APPDATA%/Godot/app_userdata/THE CAGE`) was backed up to:
  `C:\Users\EDUKULLA DEEKSHITH\AntigravityProjects\hi_saves_backup_20261225`
  containing `the_cage_save.json` (1122 bytes), `the_cage06_checkpoint.json` (564 bytes), `the_cage_save.backup_20261213_085850.json`, and `the_cage_settings.cfg`.

## 2. Explicit Migration Strategy (No Silent Assignment)
- `ProfileManager.check_and_backup_legacy_saves()` inspects `user://the_cage_save.json`, `user://the_cage06_checkpoint.json`, and `user://the_cage07_checkpoint.json` on first run.
- Legacy files are copied (never deleted) into `user://legacy_backup/`, and `legacy_available = true` is recorded in `profiles_index.json`.
- **No new profile silently inherits legacy progress.**
- On `UI/ProfileSelection.tscn`, an **"IMPORT LEGACY SAVE AS NEW PROFILE"** button appears when `legacy_available && !legacy_imported`, allowing the player to explicitly enter a username and import their backed-up progress into a dedicated `profile_XXX/` folder.

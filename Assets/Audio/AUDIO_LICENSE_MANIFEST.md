# THE CAGE — Audio Source & Licence Manifest

This manifest tracks all audio architecture and external CC0 drop-in slots used by `Scripts/Audio/HorrorAudioManager.gd`.

## Active Runtime Architecture (Hybrid)
1. **External CC0 Asset Slots (`res://Assets/Audio/`)** — Checked at runtime via `ResourceLoader.exists(...)`:
   - `Assets/Audio/player/step_concrete.ogg`
   - `Assets/Audio/player/step_metal.ogg`
   - `Assets/Audio/player/step_water.ogg`
   - `Assets/Audio/ambience/{chamber,blackout,industrial,crimson,forest,lockdown,duplication}.ogg`
   - `Assets/Audio/enemies/{breath,growl,step,search,chase,attack,distant}.ogg`
2. **Procedural Fallback (`Scripts/ProceduralAudio.gd` + `HorrorAudioManager.gd`):**
   - Synthesizes 16-bit 22,050 Hz `AudioStreamWAV` streams in-memory when external `.ogg` files are not present, with `AudioStreamRandomizer` pitch/volume variation and an `AudioEffectReverb` (`HorrorSFX`) bus.

## Approved CC0 Replacement Sources (Zero Attribution Required)
- **Kenney.nl CC0 Packs** (Impact Sounds, Interface Sounds, RPG Audio) — Licence: CC0 1.0 Universal (`https://kenney.nl/assets`)
- **Freesound.org CC0 Filter** (`license:"Creative Commons 0"`) — Only verified CC0 1.0 uploads; no copyrighted or NC/ND tracks permitted.

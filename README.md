# THE CAGE

A minimalist sci-fi puzzle game built with **Godot 4.x**.

## Project Structure

- `Game/Cage01/` — First chamber (`Main.tscn` and `Cage01.gd`)
- `Assets/` — Models, textures, audio, and materials (Cage 01 uses lightweight Godot primitive meshes)
- `Scripts/` — Shared gameplay scripts
- `UI/` — Shared HUD and interface scenes
- `Documents/` — Design notes and specifications

## Cage 01: The Intro Chamber

An enclosed 5m x 5m x 3m chamber introducing core movement and interaction:

- **Move:** `W` `A` `S` `D` or Arrow keys
- **Look:** Mouse (press `Esc` to release/recapture cursor)
- **Interact:** `E` when near the north-wall console

### Objective
Approach the console on the north wall, press `E` to activate it (glows `#3498DB`), and exit through the south-wall sliding door (`#E74C3C` glow) to complete Cage 01.

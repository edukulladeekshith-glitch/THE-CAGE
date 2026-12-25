# THE CAGE — PERFORMANCE & STABILITY AUDIT

**Test Hardware:** Qualcomm Adreno X1-45 GPU, Godot `4.7.2.stable` Forward+ Vulkan  
**Test Conditions:** `1920×1080`, `VSYNC_DISABLED`, isolated `--user-data-dir` (`task-6879`)

---

## 1. Scene-by-Scene `1920×1080` Benchmark Results (`task-6879`)

| Scene | Avg FPS | CPU (ms) | GPU (ms) | Draw Calls | Nodes | Orphans | VRAM (MB) | PC 60 FPS Target |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| **MainDashboard** | `43.6` | `1.03` | `21.18` | `94` | `343` | `0` | `235.3` | **FAIL** (SubViewport `CharacterShowcase` + full-res 3D lobby) |
| **Cage 01** | `45.9` | `0.84` | `21.25` | `42` | `340` | `0` | `607.5` | **FAIL** (default `scaling_3d_scale=1.0`, MSAA 2x, `GPUParticles3D`, shaders) |
| **Cage 02** | `93.8` | `0.53` | `10.11` | `42` | `398` | `0` | `270.9` | **PASS** |
| **Cage 03** | `69.7` | `0.86` | `13.79` | `190` | `679` | `0` | `312.2` | **PASS** |
| **Cage 04** | `73.7` | `0.75` | `12.92` | `68` | `635` | `0` | `289.3` | **PASS** |
| **Cage 05 (Chamber)** | `70.9` | `0.74` | `13.54` | `117` | `880` | `0` | `321.8` | **PASS** (Forest combat: `57.8–58.6 FPS` @ `scale=0.72`) |
| **Cage 06** | `43.9` | `1.09` | `21.37` | `175` | `683` | `0` | `904.7` | **FAIL** (MEDIUM preset uses `ssao_enabled=true`, `MSAA_2X`, `scale=0.85`, high VRAM) |
| **Cage 07** | `72.9` | `0.99` | `12.36` | `124` | `704` | `0` | `801.0` | **PASS** (`glow=false`, `ssao=false`, `MSAA_DISABLED`, `scale=0.78`) |

---

## 2. Stability, Leaks & Android Assessment

- **Node / Orphan Leaks:** `0` orphan nodes across all 8 scenes and across all 5 repetitions of the 4-transition loop (`task-6875`, `task-6879`).
- **RenderingServer Texture RID Leak:** `WARNING: 7 RIDs of type "Texture" were leaked` on exit in `task-6757`, `task-6875`, and `task-6879` (recurring engine/procedural `ImageTexture` cleanup issue).
- **ObjectDB Leak on Full Transition Loop:** `WARNING: 1 ObjectDB instance was leaked at exit` observed in `task-6875` after 5x multi-cage transitions.
- **High VRAM in Cage 06 (`904.7 MB`) & Cage 07 (`801.0 MB`):** **RISK** for lower-RAM Android devices due to procedural textures + `SubViewport` / SSAO / MSAA allocations.
- **Android Performance (`30 FPS` target):** **NOT TESTED** (`ADB_NOT_INSTALLED`; no physical Android device or emulator connected).

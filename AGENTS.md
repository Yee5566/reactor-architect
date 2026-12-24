# AGENTS.md — Reactor Architect Codebase Guide for AI Assistants

This repository contains **Reactor Architect (核反應器架構師)**, a 3D Q-style low-poly nuclear reactor educational & simulation game built in **Godot 4.4.1-stable** (`GL Compatibility` renderer, pure GDScript) with automated **GitHub Pages WebGL 2.0** deployment.

> **Educational Boundary**: All neutronics, reactivity, kinetics, and thermal parameters are fictional dimensionless educational surrogate models. This project is **not** an engineering reactor analysis tool and is **not** affiliated with NuScale Power. Do not add MCNP/OpenMC/Serpent or proprietary commercial fuel cross-sections.

---

## 1. Architecture Overview (5 Decoupled Layers)

1. **Data Layer** (`scripts/data/`, `scripts/fuel/FuelDefinition.gd`, `scripts/reactor/CoreTopologyDefinition.gd`, `scripts/reactor/ReactorDefinition.gd`, `data/`):
   - Modular `.tres` resources for fuels (`fuel_l`, `fuel_m`, `fuel_h`, `fuel_ba`, `dummy`) and reactors (`nuscale_smr.tres`: 7×7 circular-masked 37-slot NuScale-inspired SMR core).
2. **Simulation Layer** (`scripts/simulation/` — **strictly pure `RefCounted`, ZERO `Node` / scene / UI dependencies**):
   - `ToyCoreSolver.gd`: 2D single-group diffusion-inspired Cholesky + Power Iteration eigenvalue solver (~3.3 ms for 37 slots). Unloaded valid slots automatically act as **Water Moderator** so partial cores can be analyzed and started without filling all 37 slots.
   - `PowerDistribution.gd`: Assembly-level Radial PPF (`P_max / P_avg` over fissile slots) and educational reactivity `rho = (k - 1) / k`.
   - `GameKinetics.gd`: 1-delayed-group surrogate kinetics with control rod insertion, negative fuel/coolant temperature feedback, and SCRAM.
   - `ThermalModel.gd`: Lumped natural circulation buoyancy flow + post-SCRAM persistent Decay Heat.
3. **Reactor State & Control Layer** (`scripts/reactor/`):
   - `CoreSnapshot.gd`, `CoreState.gd`, `ReactorStateMachine.gd` (10 states), `ReactorController.gd` (orchestrates solver, transient ticks, 180-sample telemetry ring buffers, and refueling state locks).
4. **Gameplay, Inventory & Persistence Layer** (`scripts/inventory/`, `scripts/interaction/`, `scripts/missions/`, `scripts/save/`):
   - `FuelInventory.gd`: **Unlimited supply** (`is_unlimited() == true`) that dynamically mints & recycles unique `ASM-<TYPE>-<NNN>` IDs so players can fill all 37 slots with 100% of any single fuel type.
   - `FuelHandling.gd`: Multi-carry batch stack (up to `MAX_CARRY_CAPACITY = 37`, supporting mixed fuel types, LIFO placement, click-and-drag painting, and `return_all_carried_to_storage`), slot/state lock guards, core load/unload.
   - `InteractionManager.gd`: `E` (interact / enter core), `F` (place / return), `Q` (exit core view), `V` (cycle Normal / Cutaway / Analysis), `Tab` (toggle Core View), `Esc` (close modals).
   - `MissionManager.gd`: 7-step nuclear engineering Tutorial + Sandbox mode + `S/A/B/C` core scoring.
   - `SaveManager.gd`: Local `user://` JSON save/load (Windows AppData & Web IndexedDB).
5. **Presentation & UI Layer** (`scripts/world/`, `scripts/player/`, `scripts/visualization/`, `scripts/ui/`, `scripts/core/`):
   - `NuScaleReactor3D.gd`, `CoreGrid.gd` (with machined lower core plate & PWR baffle blocks), `FuelAssembly.gd`, `PowerPlantWorld.gd`, `CharacterAvatar.gd` (4 switchable avatars: Human, Shiba, Cat, Capybara), `ProceduralTextures.gd`, `VisualShaders.gd`, `SoundSynth.gd`, `MainHUD.gd`, `ControlPanel.gd`, `TrendChart.gd`.

---

## 2. Engine & Compatibility Constraints

- **Godot Version**: `4.4.1-stable` (`GL Compatibility` renderer).
- **WebGL 2.0 Single-Threaded**: Keep `variant/thread_support=false` in `export_presets.cfg` so GitHub Pages and static hosts work with zero COOP/COEP headers.
- **Shaders**: Any custom shader in `VisualShaders.gd` must remain `GL Compatibility` (OpenGL ES 3 / WebGL 2.0) valid.
- **Localization**: Edit `localization/translations.csv` (wrap any cell containing commas in double quotes `"..."`, and run `--import` before testing/exporting). Fuel labels use bold dark high-contrast typography via `GameManager.get_bold_font()`.

---

## 3. Running Tests & Local Preview

Run the automated headless test suite (`21` tests across unit & integration suites) before every commit:

```bash
# Re-import CSV/resources if modified
godot --headless --path . --import --quit

# Run full automated test suite (must exit 0 with 0 Failed & 0 SCRIPT ERROR)
godot --headless --path . -s res://tests/test_runner.gd
```

Export WebGL build locally:
```bash
godot --headless --path . --export-release "Web" builds/web/index.html
node web/serve_web.mjs
```

---

## 4. Automatic Online Deployment (GitHub Pages)

Pushing any commit to `main` triggers `.github/workflows/deploy-pages.yml`, which automatically:
1. Installs Godot `4.4.1-stable` + Web export templates on Ubuntu,
2. Runs `--import` and the full headless test suite (`res://tests/test_runner.gd`),
3. Exports the single-threaded WebGL 2.0 build using `web/custom_shell.html`,
4. Publishes directly to **GitHub Pages** (`https://<owner>.github.io/<repo>/`).

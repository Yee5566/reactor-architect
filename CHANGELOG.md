# Changelog

All notable changes to **Reactor Architect** are documented in this file.

## [1.2.0] - 2026-12-25 (Multi-Carry Batch Fuel System & Deep Codebase Performance Optimization)
### Added
- **Batch Multi-Carry Fuel Handling (`FuelHandling.gd`, `FuelInventory.gd`, `MainHUD.gd`, `InteractionManager.gd`)**:
  - Players can now carry up to **37 fuel assemblies simultaneously** (including mixed fuel types!) with strict unique `Assembly ID` accounting invariants.
  - Added **`拿 1 束` / `拿 5 束` / `拿 10 束` / `拿滿 (37)`** batch pickup buttons on every card in `燃料庫存與資訊面板`, **`Shift+E`** (5× pickup) and **`Shift+F`** (return all) shortcuts at 3D storage racks, a 1-click **`全部歸還`** button on the Carry Card, and stacked 3D carried bundle cluster visuals on the engineer.
  - Added **Click & Drag Continuous Fuel Painting** in Core View so players holding a batch can sweep the cursor across empty slots to load an entire core in seconds.

### Optimized
- **Zero-Churn Pooled Fuel Inventory UI & Coalesced Deferred Refresh (`MainHUD.gd`, `Main.gd`)**: Replaced per-action inventory UI destroy/rebuild loops with persistent pooled cards, shared button `StyleBoxFlat` templates, and frame-coalesced `request_refresh()` / `_queue_heatmap_refresh()` (reducing Clear Core / Save Load overhead from ~74 UI rebuilds to **1**).
- **Batched `TrendChart` Rendering (`TrendChart.gd`)**: Replaced up to `895` individual `draw_line()` calls with a single pre-allocated `PackedVector2Array` and **5 batched `draw_polyline()` calls**.
- **Zero-Allocation 60 Hz Physics Checks & Batch Inventory Signals (`ReactorController.gd`, `FuelInventory.gd`)**: Replaced per-tick `in [...]` heap array allocations with `match`/direct comparisons and added batch `take_multiple_from_storage` / `return_multiple_to_storage` signal coalescing.
- **Faster `ToyCoreSolver` & Topology Caching (`ToyCoreSolver.gd`, `CoreTopologyDefinition.gd`)**: Precomputed inverse Cholesky diagonals (`inv_diag`) and hoisted row index offsets in Power Iteration; cached valid slot coordinate masks in `CoreTopologyDefinition`.
- **GPU Buffer & Shader Uniform Efficiency (`PowerPlantWorld.gd`, `NuScaleReactor3D.gd`, `ControlPanel.gd`)**: Shared `BoxMesh` geometries by size key across the plant, cached button StyleBoxes in `ControlPanel`, and dirty-checked water shader `cherenkov_boost` uploads.
- **Regression Suite Expanded to `23 / 23 PASS`** (including `test_batch_multi_carry_mixed_types_and_capacity_limit`).

## [1.1.1] - 2026-12-24 (Pixel-Perfect Core Slot Mouse Picking & Placement Fix)
### Fixed
- **Eliminated 1–3 Slot Oblique Camera Parallax When Placing Fuel**: Replaced tall `1.4m` empty-slot collision boxes in `CoreGrid.gd` with exact analytical ray-to-slot-plane (`local y = 0.038m`) intersection (`CoreGrid.pick_slot_from_ray`) when carrying fuel, plus dynamic per-slot colliders (thin `0.08m` pads when empty, tall `1.28m` colliders only when occupied).
- **Exact Click-Coordinate Placement**: Updated `InteractionManager._handle_primary_click` to resolve the clicked slot directly from the click event's screen position rather than the prior frame's hover cache.
- **Visual Cursor & Label Alignment**: Lowered empty-slot coordinate labels (`A3..G5`) onto the slot face (`y = 0.085m`) to remove floating text parallax and differentiated active hover target (bright cyan) from previously selected slot (warm gold).
- **Regression Coverage**: Added `test_oblique_ray_slot_picking_zero_parallax` testing all 37 NuScale slots from `-72°` and `-44°` camera rays (**`22/22 PASS`**).

## [1.1.0] - 2026-12-13 (Unlimited Fuel, Bold High-Contrast Typography, Visual Overhaul & Shareable Web Edition)
### Added & Changed
- **Unlimited Fuel Assembly Supply**: Removed all fixed stock limits (`20/20`, `16/16`, etc.) in `FuelInventory.gd`, dynamically minting and recycling unique `ASM-<TYPE>-<NNN>` IDs so players can load 100% of the 37-slot NuScale core with any single fuel type.
- **Renamed Burnable-Poison Fuel**: Updated `FUEL_BA` to **`含可燃毒物的燃料 (3.5%)`** (`Fuel with Burnable Poison (3.5%)`) alongside intuitive enrichment labels (`2.0%`, `3.5%`, `4.9%`, `0% 無燃料`).
- **Deep Dark Bold Fuel Typography**: Added cached `FontVariation` bold font (`GameManager.get_bold_font()`, `variation_embolden = 0.65`) and high-contrast warm-ivory plates with deep ink-black text (`Color(0.04, 0.07, 0.14)`) across 3D `FuelStorageRack` signboards, 2D `FuelInventory` cards, `Carry` card, `Prompt` banner, and `SlotInspector` fuel badges.
- **Major 3D Scene & Reactor Visual Refinement**:
  - Calibrated `GL Compatibility` lighting & surface albedos to eliminate highlight blowout on WebGL 2.0.
  - Upgraded `ProceduralTextures` to `256×256` beveled epoxy floor tiles, architectural paneled cleanroom walls, high-contrast rounded signboard placards, and cylindrical-shaded fuel pin grids.
  - Added H-beam steel columns, mullioned clerestory windows, color-coded North-wall piping & valve wheels, dual-girder overhead gantry crane with trolley drum & beacon, stainless-lined reactor pool with underwater LED lights, lifebuoy & radiation monitor pedestal, and multi-stage HP/LP turbine-generator skid.
  - Added machined dark-gunmetal `LowerCorePlate` and stainless PWR **Core Baffle Former** blocks framing the 37-slot cruciform core inside `CoreGrid`, plus smooth 44-segment `NuScaleReactor3D` vessel geometry and dual-bank counter-tilted helical steam generator coils.
- **Shareable Branded WebGL Edition**: Added custom HTML5 web shell (`web/custom_shell.html` with animated reactor loader, OpenGraph social share tags for LINE/Discord, and 1-click Fullscreen toggle), ready-to-upload `builds/ReactorArchitect_Web_Share.zip` (for itch.io / Netlify Drop / Cloudflare Pages), `.github/workflows/deploy-pages.yml`, and `start_web_preview.bat`.

## [1.0.1] - 2026-12-12 (Code Hardening, Performance Optimization & Art/Shader Polish)
### Fixed & Optimized
- Prevented 3D core-slot raycasts from piercing open UI modals/buttons via `viewport.gui_get_hovered_control()` guard in `InteractionManager`.
- Eliminated right-side UI overlap between `SlotInspector` and `AnalysisPanel` by docking `SlotInspector` cleanly at Bottom-Center.
- Added automatic safe return of carried fuel assemblies to `FuelInventory` prior to reactor `STARTUP` lock.
- Fixed potential sticky right-mouse orbit drag in `CameraController` when releasing RMB over UI panels or losing browser focus.
- Hardened `SaveManager.load_core_layout` against empty/corrupt JSON, duplicate grid coordinates, invalid field types, and mid-analysis loads.
- Replaced dynamic node creation/destruction in `FuelStorageRack` (`_mini_bundle_nodes`), `MainHUD` (`_legend_rects`), and per-frame FPS/time string formatting with pre-allocated pools, shared highlight materials, and 1 Hz dirty checks; disabled shadow casting on flat floor decals to eliminate WebGL shadow acne.

### Art & Visual Polish
- Added `VisualShaders.gd` GL Compatibility animated rippling water & caustic Cherenkov pool shader.
- Added 5×5 top-cap fuel-pin matrix texture on `FuelAssembly`, cutaway vessel structural ribs & header manifolds on `NuScaleReactor3D`, industrial corner posts & safety bars on `FuelStorageRack`, East Hall Steam Turbine-Generator deck & piping, Control Room ergonomic swivel chair & glowing wall-mounted Plant Mimic Schematic Board.
- Added periodic natural eye-blinking across all 4 Q-style character avatars, pink inner ears on Ginger Cat Engineer, and an iconic mini tangerine/yuzu on top of Capybara Engineer's hard hat.
- Expanded automated regression test suite to **21 tests** (`21/21 PASS`, zero script errors).

## [1.0.0] - 2026-12-12 (Stage 4 / Phases 7–9: Official v1.0 Release — Tutorial, Save System & Animal Avatars)
### Added
- Four switchable Q-style character avatars in `CharacterAvatar.gd`: Human Engineer, Shiba Inu Engineer, Ginger Cat Engineer, and Capybara Engineer (plus 4 uniform palettes).
- `MissionManager` implementing all 7 interactive nuclear engineering Tutorial lessons (Section 13.2), Sandbox Mode toggle, accurate physics concept tips (reviewed against Section 17.3 misconceptions), and `S/A/B/C` Core Design Evaluation scoring.
- `SaveManager` providing local `user://` JSON persistence for core fuel configurations, tutorial progress, language, and avatar preferences (compatible with Windows Desktop and WebAssembly IndexedDB).
- Additional Control Room abnormal event ("Rod Withdrawal Perturbation") alongside "Secondary Cooling Drop".
- Expanded automated headless test suite to 19 tests (`19/19 PASS`, zero script errors) and packaged official `v1.0.0` Windows x64 and single-threaded WebGL 2.0 builds.

## [0.6.0] - 2026-12-12 (Stage 3 / Phase 6: Simulated Startup, Kinetics, Thermal Model & Control Room)
### Added
- `GameKinetics` dimensionless 1-delayed-group kinetics surrogate (control rod reactivity, delayed neutron inertia, negative fuel/coolant temperature feedback, SCRAM shutdown).
- `ThermalModel` lumped-parameter natural circulation & decay heat surrogate (buoyancy-driven natural circulation flow, secondary cooling capability, and post-SCRAM residual decay heat requiring cooldown).
- `ControlPanel` with interactive Control Rod & Secondary Cooling sliders, abnormal Cooling Drop test event, Start Up / SCRAM / Cooldown controls, and real-time multi-series `TrendChart` backed by fixed-size 180-sample ring buffers.
- 3D animated Control Rod Cluster, dynamic power-scaled Cherenkov glow, warning pulse & thermal coolant bead shift in `NuScaleReactor3D`, plus Temperature Proxy 3D heatmap mode in `CoreGrid`.
- Zero-asset procedural `SoundSynth` (WebAssembly-safe in-memory WAV chimes and alarm tones).
- Expanded automated test suite to 16 tests verifying kinetics stabilization, post-SCRAM decay heat persistence, cooling loss response, and dt-spike numerical stability.

## [0.5.0] - 2026-12-11 (Stage 2: ToyCoreSolver, Scientific Visualization, Q Exit & 3D Visual Polish)
### Added
- Dedicated `exit_core_view` (`Q`) Input Map action to smoothly exit Core Loading / Analysis View back to third-person character control.
- Pure GDScript `ToyCoreSolver` (2D diffusion-inspired eigenvalue solver) and `PowerDistribution` (Assembly-level Radial PPF and educational reactivity), treating unloaded valid slots as **Water Moderator** so partial-core analysis and startup work without filling all 37 slots.
- `HeatmapRenderer` (Viridis & Blue-Red color scales, Fixed vs Auto range) with 4 visualization modes on the 3D core: Fuel Type, Relative Flux Heatmap (showing neutron diffusion across water moderator slots), Relative Power Heatmap, and 3D Power Bars.
- Interactive Core Analysis Window (k-eff, criticality state, PPF, revision comparison) and Control Room Startup / SCRAM / Cooldown flow.
- `ProceduralTextures` and major 3D visual upgrades: cleanroom floor tiles, yellow/black hazard stripes, diamond-plate refueling bridge, multi-pin textured fuel assemblies with spacer grids & lifting bail handles, bolted NuScale SMR vessel with CRDM housings, steam piping, operating Cherenkov pool glow, and upgraded Q-style Engineer (goggles, smile, backpack, ground shadow).
- Expanded automated test suite to 13 tests (covering all Section 17.2 math cases and partial-core startup/SCRAM).

## [0.3.0] - 2026-12-11 (Phase 3: Fuel Loading System)
### Added
- Five educational fuel assembly definitions (`FUEL_L`, `FUEL_M`, `FUEL_H`, `FUEL_BA`, `DUMMY`) with fictional dimensionless material profiles.
- Unique `Assembly ID` tracking (`FuelAssemblyRecord`) and `FuelInventory` accounting.
- Full `FuelHandling` workflow: pick up from storage rack, carry scaled assembly, place into valid empty core slot with smooth lowering animation, unload from core, and return to storage rack.
- Strict invariant guards preventing duplicate assembly IDs, double-loading, invalid-slot loading, over-carry, and refueling during locked reactor states.
- Main HUD, Fuel Inventory & Catalog panel, Slot Inspector, and bilingual (`zh_TW` / `en`) live switching.

## [0.2.0] - 2026-12-11 (Phase 2: NuScale-inspired Reactor Module)
### Added
- Modular `ReactorDefinition` and `CoreTopologyDefinition` resources supporting non-square masked grids.
- Bundled two data-driven core presets: `5x5` cruciform (21 valid slots) and `7x7` circular-masked SMR (37 valid slots).
- `NuScaleReactor3D` with three view modes (`NORMAL`, `CUTAWAY`, `ANALYSIS`), simplified reactor pool, helical steam generator coils, and natural circulation visual cues.
- Interactive `CoreGrid` with slot labels (`A1..`), hover/proximity highlighting, and raycast selection in core view.

## [0.1.0] - 2026-12-11 (Phase 1: Q-Style 3D Plant World & Engineer)
### Added
- Bright low-poly `PowerPlantWorld` containing Fuel Storage Area, Fuel Handling Area, Reactor Hall, and Control Room.
- Q-style `PlayerEngineer` with `WASD` + `Shift` camera-relative movement, collision, and procedural idle/walk/run/carry animations.
- Smooth orbiting/zooming third-person `CameraController` with `SpringArm3D` wall avoidance and core top-down focus transition.
- Proximity `InteractionManager` and contextual HUD prompts.

## [0.0.1] - 2026-12-11 (Phase 0: Project Initialization)
### Added
- Initialized Git repository and Godot `4.4.1-stable` project with `GL Compatibility` renderer.
- Configured full Input Map, Autoloads (`GameManager`, `PerformanceMonitor`), bilingual `translations.csv`, Headless `test_runner.gd`, and Windows x64 + single-threaded Web export presets.

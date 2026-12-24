# Reactor Architect — Game Design Notes (Stage 1)

## Core Gameplay Loop
1. Walk through the bright Q-style low-poly Nuclear Plant as the Engineer avatar (swappable avatar slot ready for future animal/creature characters).
2. Approach one of the five color-coded Fuel Storage Racks (`FUEL_L`, `FUEL_M`, `FUEL_H`, `FUEL_BA`, `DUMMY`) in the Fuel Storage Area and press `E` to pick up a uniquely identified fuel assembly (`ASM-...`).
3. Carry the miniature assembly across the Fuel Handling Area onto the Reactor Hall refueling bridge.
4. Press `V` to switch the NuScale-inspired SMR vessel between **Normal**, **Cutaway** (showing the riser, helical steam generator coils, and natural circulation coolant flow), and **Analysis** (exposing the 37-slot 7×7 circular-masked core grid).
5. Press `Tab` (or click `Core View`) to switch smoothly to top-down core framing, press `F` or Left-Click any empty valid slot (`A3..G5`) to lower the fuel assembly smoothly into the core, or press `E` while empty-handed to unload and rearrange assemblies.
6. Walk to the Control Room Console (or click `Analyze` / `Control Panel`) to inspect core revision readiness for Stage 2 (`ToyCoreSolver`) and Stage 3 (`GameKinetics` / `ThermalModel`).

## Character Avatar Extensibility
- Player movement (`PlayerController.gd`) is completely decoupled from visual skin (`CharacterAvatar.gd`).
- Future cute animal/creature avatars (e.g., Shiba, Cat, Capybara, Penguin) only need to extend `CharacterAvatar`, provide a `carry_socket`, and override `update_animation(...)`.

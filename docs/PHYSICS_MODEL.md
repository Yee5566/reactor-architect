# Reactor Architect — Educational Core Physics Model (`ToyCoreSolver`)

> **Disclaimer**: All parameters in `ToyCoreSolver` are dimensionless fictional educational surrogates. They do NOT represent real NuScale US460 cross-sections, enrichment, or safety limits.

## 1. Discrete 2D Single-Group Diffusion-Inspired Model
For every valid core slot $i \in \{0, \dots, N-1\}$ defined by `CoreTopologyDefinition`:
$$\Sigma_{a,i}\phi_i + L_{i,\text{bound}}\phi_i + \sum_{j \in \mathcal{N}(i)} \frac{2 D_i D_j}{D_i + D_j}(\phi_i - \phi_j) = \frac{1}{k_{\text{sim}}}(\nu\Sigma_f)_i \phi_i$$

- **Empty Valid Slots = Water Moderator / Reflector**: Any valid slot without a loaded fuel assembly automatically receives fictional dimensionless water moderator coefficients (`diffusion_coeff = 0.72`, `absorption_coeff = 0.04`, `nu_fission_coeff = 0.0`, `power_weight = 0.0`), allowing partial-core analysis and startup without requiring all 37 slots to be loaded.
- **Matrix Structure**: Because $D_i > 0, \Sigma_{a,i} > 0$, the loss-and-leakage operator $M$ is a symmetric positive-definite M-matrix, solved via pre-factored Cholesky $M = L L^T$ + Power Iteration in ~3–4 ms in single-threaded GDScript/WebAssembly.

## 2. Relative Power & Assembly-Level Radial PPF
- Only active fissile fuel slots $\mathcal{F} = \{i \mid w_{p,i} > 0\}$ contribute to fission power; empty water moderator slots and `DUMMY` elements strictly have `relative_power = 0.0` and are excluded from the PPF average denominator.
- Normalized so $\frac{1}{|\mathcal{F}|}\sum_{i \in \mathcal{F}} P_i = 1.0$, giving $\text{PPF} = \max_{i \in \mathcal{F}} P_i$.
- Zero fissile fuel returns `SimulationResult.Status.ZERO_FISSILE` with `PPF = N/A` (no division by zero, no `NaN`/`Infinity`).

## 3. Dimensionless Kinetics Surrogate (`GameKinetics`)
- Educational 1-delayed-group surrogate capturing control rod worth ($u_{\text{rod}} \in [0, 1]$), delayed neutron precursor inertia, negative fuel & coolant temperature feedback, and SCRAM shutdown reactivity:
$$\rho_{\text{eff}}(t) = \rho_{\text{core}} - \rho_{\text{rod,max}} u_{\text{rod}} - \alpha_f (T_f - T_{f0}) - \alpha_c (T_c - T_{c0}) - \rho_{\text{scram}}$$
- Integrated via sub-stepped semi-implicit scheme for unconditional stability under browser frame spikes.

## 4. Lumped Thermal-Hydraulic & Decay Heat Surrogate (`ThermalModel`)
- Tracks dimensionless fuel temperature $T_f$, coolant temperature $T_c$, buoyancy-driven natural circulation flow $\dot{m}_{\text{nat}} \propto \sqrt{\max(0, T_c - T_{\text{sink}})}$, secondary cooling capability, and a fission-product **Decay Heat** reservoir $P_{\text{decay}}(t)$ that persists after SCRAM and decays gradually during `COOLDOWN`.

extends RefCounted
## Unit tests for GameKinetics and ThermalModel verifying educational reactor dynamics (Sections 9 & 17.3).


func test_control_rods_and_temperature_feedback_stabilize_power() -> Array:
	var errors: Array = []
	var kin := GameKinetics.new()
	var th := ThermalModel.new()
	th.reset_cold_shutdown()
	kin.reset_shutdown(1.14)
	kin.begin_startup(0.25) # Partially withdrawn rods

	# Run 25 simulated seconds -> power should rise smoothly and self-stabilize via negative temp feedback
	for _i in range(250):
		kin.step(0.1, th.fuel_temp_index, th.coolant_temp_index, true)
		th.step(0.1, kin.fission_power, 1.15)

	var p_withdrawn := kin.fission_power
	var tf_hot := th.fuel_temp_index
	var tc_hot := th.coolant_temp_index

	if p_withdrawn <= 0.25 or p_withdrawn >= 2.4:
		errors.append("Expected stabilized operating power between 0.25 and 2.4, got %.3f" % p_withdrawn)
	if tf_hot <= tc_hot or tc_hot <= ThermalModel.AMBIENT_TEMP + 0.15:
		errors.append("Expected Fuel Temp > Coolant Temp > Ambient, got Tf=%.3f Tc=%.3f" % [tf_hot, tc_hot])
	if th.natural_circ_flow <= 0.35:
		errors.append("Expected natural circulation flow to increase when heated, got %.3f" % th.natural_circ_flow)

	# Insert control rods deeper (0.25 -> 0.65) -> power must decrease
	kin.set_control_rod_insertion(0.65)
	for _i in range(120):
		kin.step(0.1, th.fuel_temp_index, th.coolant_temp_index, true)
		th.step(0.1, kin.fission_power, 1.15)

	if kin.fission_power >= p_withdrawn * 0.7:
		errors.append("Inserting control rods should reduce power: before=%.3f after=%.3f" % [p_withdrawn, kin.fission_power])

	print("    [Info] Stabilized operating point: P=%.3f, Tf=%.3f, Tc=%.3f, NatFlow=%.3f, P_after_rods=%.3f" % [
		p_withdrawn, tf_hot, tc_hot, th.natural_circ_flow, kin.fission_power
	])
	return errors


func test_post_scram_decay_heat_persists_and_cools_gradually() -> Array:
	var errors: Array = []
	var kin := GameKinetics.new()
	var th := ThermalModel.new()
	th.reset_cold_shutdown()
	kin.reset_shutdown(1.16)
	kin.begin_startup(0.20)

	# Operate at power for 30s to build fission-product decay heat
	for _i in range(300):
		kin.step(0.1, th.fuel_temp_index, th.coolant_temp_index, true)
		th.step(0.1, kin.fission_power, 1.1)

	var pre_scram_power := kin.fission_power
	kin.trigger_scram()

	# 2 seconds after SCRAM: fission power should plummet, BUT decay heat MUST remain > 0!
	for _i in range(20):
		kin.step(0.1, th.fuel_temp_index, th.coolant_temp_index, false)
		th.step(0.1, kin.fission_power, 1.1)

	if kin.fission_power > pre_scram_power * 0.15:
		errors.append("Fission power should drop rapidly after SCRAM: pre=%.3f post=%.3f" % [pre_scram_power, kin.fission_power])
	if th.decay_heat_index <= 0.02:
		errors.append("Post-SCRAM decay heat must NOT vanish immediately! Got %.4f" % th.decay_heat_index)
	if th.total_thermal_power <= 0.02:
		errors.append("Total thermal power right after SCRAM must include residual decay heat")

	var decay_at_2s := th.decay_heat_index

	# Continue cooling for 45 seconds -> decay heat & temperatures should decline smoothly
	for _i in range(450):
		kin.step(0.1, th.fuel_temp_index, th.coolant_temp_index, false)
		th.step(0.1, kin.fission_power, 1.1)

	if th.decay_heat_index >= decay_at_2s * 0.6:
		errors.append("Decay heat should gradually decay during cooldown: 2s=%.4f 47s=%.4f" % [decay_at_2s, th.decay_heat_index])

	print("    [Info] Post-SCRAM: P_fiss=%.4f, Decay@2s=%.4f -> Decay@47s=%.4f, Tf=%.3f" % [
		kin.fission_power, decay_at_2s, th.decay_heat_index, th.fuel_temp_index
	])
	return errors


func test_cooling_loss_raises_temperature_and_dt_spike_safe() -> Array:
	var errors: Array = []
	var kin := GameKinetics.new()
	var th := ThermalModel.new()
	th.reset_cold_shutdown()
	kin.reset_shutdown(1.15)
	kin.begin_startup(0.22)

	for _i in range(200):
		kin.step(0.1, th.fuel_temp_index, th.coolant_temp_index, true)
		th.step(0.1, kin.fission_power, 1.2)
	var tc_normal := th.coolant_temp_index

	# Reduce secondary cooling capability sharply (1.0 -> 0.30)
	th.set_cooling_capability(0.30)
	for _i in range(150):
		kin.step(0.1, th.fuel_temp_index, th.coolant_temp_index, true)
		th.step(0.1, kin.fission_power, 1.2)
	var tc_reduced := th.coolant_temp_index

	if tc_reduced <= tc_normal + 0.05:
		errors.append("Reduced cooling capability must raise coolant temperature: normal=%.3f reduced=%.3f" % [tc_normal, tc_reduced])

	# Simulate browser lag spike (dt = 5.0 seconds) -> must remain finite & non-negative
	kin.step(5.0, th.fuel_temp_index, th.coolant_temp_index, true)
	th.step(5.0, kin.fission_power, 1.2)
	if is_nan(kin.fission_power) or is_inf(kin.fission_power) or kin.fission_power < 0.0:
		errors.append("Kinetics produced invalid power after dt spike")
	if is_nan(th.fuel_temp_index) or is_inf(th.coolant_temp_index):
		errors.append("ThermalModel produced NaN/Inf after dt spike")

	return errors

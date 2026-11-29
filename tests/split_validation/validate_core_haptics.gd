extends RefCounted


func run(failures: Array[String]) -> void:
	if OS.get_name() not in ["iOS", "macOS", "visionOS"]:
		return

	# Out-of-range enum values from typed GDScript calls must return null / empty without trapping.
	var bad_param: CHHapticEventParameter = CHHapticEventParameter.create(9999, 0.5)
	if bad_param != null:
		failures.append("CHHapticEventParameter.create accepted out-of-range enum")

	var bad_dyn: CHHapticDynamicParameter = CHHapticDynamicParameter.create(-1, 0.5)
	if bad_dyn != null:
		failures.append("CHHapticDynamicParameter.create accepted out-of-range enum")

	var bad_event: CHHapticEvent = CHHapticEvent.create(9999, [], 0.0)
	if bad_event != null:
		failures.append("CHHapticEvent.create accepted out-of-range enum")

	# Wrong array item types must fail pattern creation rather than silently skipping.
	var bad_pattern: CHHapticPattern = CHHapticPattern.create([null, "oops", 42])
	if bad_pattern != null:
		failures.append("CHHapticPattern.create accepted invalid array elements")

	# AUDIO_CUSTOM with resource ID 0 must fail pattern creation.
	var bad_audio_event := CHHapticEvent.new()
	bad_audio_event.type = CHHapticEvent.AUDIO_CUSTOM
	bad_audio_event.audio_resource_id = 0
	if CHHapticPattern.create([bad_audio_event]) != null:
		failures.append("CHHapticPattern.create accepted AUDIO_CUSTOM event with resource ID 0")

	if CHHapticEvent.create_audio_custom(0, [], 0.0) != null:
		failures.append("CHHapticEvent.create_audio_custom accepted resource ID 0")

	# Missing URL and top-level JSON array must return null cleanly without aborting.
	if CHHapticPattern.create_from_url("/nonexistent/path/to/missing.ahap") != null:
		failures.append("CHHapticPattern.create_from_url accepted missing file")
	if CHHapticPattern.create_from_data("[1, 2, 3]".to_utf8_buffer()) != null:
		failures.append("CHHapticPattern.create_from_data accepted JSON array")

	# export_data must reject NaN without raising an Objective-C exception.
	var nan_param: CHHapticEventParameter = CHHapticEventParameter.create(CHHapticEventParameter.HAPTIC_INTENSITY, NAN)
	var nan_event: CHHapticEvent = CHHapticEvent.create(CHHapticEvent.HAPTIC_TRANSIENT, [nan_param], 0.0)
	var nan_pattern: CHHapticPattern = CHHapticPattern.create([nan_event])
	if nan_pattern != null:
		var exported: PackedByteArray = nan_pattern.export_data()
		if not exported.is_empty() or nan_pattern.last_error == null:
			failures.append("CHHapticPattern.export_data did not reject NaN value")

	# Reading is_ready on a new engine must not create the native engine or populate last_error.
	var engine := CHHapticEngine.new()
	if engine.is_ready:
		failures.append("CHHapticEngine.new().is_ready was unexpectedly true before start()")
	if engine.last_error != null:
		failures.append("Reading CHHapticEngine.is_ready triggered engine creation")

	# last_error must be read-only (no setter registered).
	for cls_name in ["CHHapticEngine", "CHHapticPattern", "CHHapticPatternPlayer", "CHHapticDeviceCapability"]:
		if ClassDB.class_has_method(cls_name, "set_last_error"):
			failures.append("%s unexpectedly exposes set_last_error" % cls_name)

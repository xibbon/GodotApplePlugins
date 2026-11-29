extends Node

const FRAMEWORK_CLASSES := {
	"GodotApplePluginsAVFoundation": [
		"AVAudioSession",
	],
	"GodotApplePluginsFoundation": [
		"AppleFilePicker",
		"AppleURL",
		"Foundation",
		"NSUbiquitousKeyValueStore",
		"SignalProxy",
	],
	"GodotApplePluginsGameCenter": [
		"GKAccessPoint",
		"GKAchievement",
		"GKError",
		"GKLeaderboard",
		"GKLocalPlayer",
		"GKMatch",
		"GKMatchmaker",
		"GKPlayer",
		"GameCenterManager",
	],
	"GodotApplePluginsStoreKit": [
		"ProductView",
		"StoreKitManager",
		"StoreProduct",
		"StoreTransaction",
		"StoreView",
	],
	"GodotApplePluginsAuthenticationServices": [
		"ASAuthorizationAppleIDCredential",
		"ASAuthorizationController",
		"ASPasswordCredential",
		"ASWebAuthenticationSession",
	],
	"GodotApplePluginsARKit": [
		"ARAnchor",
		"ARCamera",
		"ARFrame",
		"ARSession",
		"ARWorldTrackingConfiguration",
	],
	"GodotApplePluginsCoreMotion": [
		"CMAccelerometerData",
		"CMAltimeter",
		"CMDeviceMotion",
		"CMHeadphoneMotionManager",
		"CMMotionActivityManager",
		"CMMotionManager",
		"CMPedometer",
	],
	"GodotApplePluginsCoreHaptics": [
		"CHHapticError",
		"CHHapticParameterAttributes",
		"CHHapticDeviceCapability",
		"CHHapticEventParameter",
		"CHHapticDynamicParameter",
		"CHHapticParameterCurveControlPoint",
		"CHHapticParameterCurve",
		"CHHapticEvent",
		"CHHapticPattern",
		"CHHapticPatternPlayer",
		"CHHapticAdvancedPatternPlayer",
		"CHHapticEngine",
	],
}


func _ready() -> void:
	var frameworks := _parse_frameworks()
	if frameworks.is_empty():
		printerr("FAIL: No --frameworks=... argument provided.")
		get_tree().quit(1)
		return

	var failures: Array[String] = []
	for framework in frameworks:
		if not FRAMEWORK_CLASSES.has(framework):
			failures.append("Unknown framework: %s" % framework)
			continue
		for cls_name in FRAMEWORK_CLASSES[framework]:
			if not ClassDB.class_exists(cls_name):
				failures.append("Missing class %s for %s" % [cls_name, framework])

	if "GodotApplePluginsCoreHaptics" in frameworks and failures.is_empty():
		var validator_script: Script = load("res://validate_core_haptics.gd")
		validator_script.new().run(failures)

	if failures.is_empty():
		print("PASS: split validation succeeded for: %s" % ", ".join(frameworks))
		get_tree().quit(0)
	else:
		for msg in failures:
			printerr("FAIL: ", msg)
		get_tree().quit(1)


func _parse_frameworks() -> Array[String]:
	var result: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frameworks="):
			var raw := arg.substr("--frameworks=".length())
			for item in raw.split(",", false):
				var trimmed := item.strip_edges()
				if not trimmed.is_empty():
					result.append(trimmed)
	return result

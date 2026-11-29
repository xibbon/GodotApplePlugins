# Using Apple's CoreHaptics APIs with Godot

This is a guide on using the CoreHaptics APIs in this Godot addon. For
an overview of what you can do with CoreHaptics, check [Apple's
CoreHaptics Documentation](https://developer.apple.com/documentation/corehaptics/).

As with the rest of GodotApplePlugins, the binding surfaces the same
class names that Apple uses for their own data types (`CH*`) to simplify
looking things up and finding resources online. Method and property names
follow the Godot naming scheme (`snake_case` instead of `camelCase`).

# Table of Contents

* [Available Types](#available-types)
* [Platform Notes](#platform-notes)
* [Engine Lifecycle and Audio Session](#engine-lifecycle-and-audio-session)
* [Examples](#examples)

# Available Types

The CoreHaptics binding is documented in `doc_classes/` and in the
published API reference. The surface includes:

## Engine and Capabilities

* `CHHapticEngine` — manages the connection to the haptic server, starts/stops playback, creates pattern players, plays AHAP files, and registers custom audio resources
* `CHHapticDeviceCapability` — queries whether the hardware supports haptics/audio and returns parameter ranges
* `CHHapticParameterAttributes` — min, max, and default values for an event or dynamic parameter
* `CHHapticError` — wraps `CHHapticErrorCode` values and localized error messages

## Events, Parameters, and Patterns

* `CHHapticEvent` — describes a transient or continuous haptic or audio event
* `CHHapticEventParameter` — initial intensity, sharpness, envelope, or audio parameter on a `CHHapticEvent`
* `CHHapticDynamicParameter` — dynamically modulates active and future events in a playing pattern
* `CHHapticParameterCurve` — interpolates a dynamic parameter over time using control points
* `CHHapticParameterCurveControlPoint` — a single `(relative_time, value)` control point on a curve
* `CHHapticPattern` — immutable composition of events, dynamic parameters, parameter curves, or AHAP data

## Pattern Players

* `CHHapticPatternPlayer` — plays, stops, cancels, mutes, and dynamically modulates a `CHHapticPattern`
* `CHHapticAdvancedPatternPlayer` — extends `CHHapticPatternPlayer` with pause, resume, seek, looping, playback rate, and a `finished` signal

# Platform Notes

* **iOS** — Full CoreHaptics support on devices with a Taptic Engine (iPhone 8 and later). Always check `CHHapticEngine.capabilities_for_hardware().supports_haptics` before creating an engine, since iPads, older devices, and the iOS Simulator report `supports_haptics == false`.
* **macOS** — CoreHaptics is linked and available on macOS 14+, though most Macs report `supports_haptics == false` for internal hardware (audio events or compatible hardware may still be supported).
* **visionOS** — CoreHaptics is linked and available; check `capabilities_for_hardware()` at runtime.
* **Linux / Windows** — All classes, methods, signals, and constants are registered by the generated C stub so your GDScript compiles without errors, but calling any method at runtime logs an unavailable error and returns a stub default (`null` for object-returning calls such as `CHHapticEngine.capabilities_for_hardware()`). Guard CoreHaptics calls with a platform check before invoking them:

```gdscript
if OS.get_name() not in ["iOS", "macOS", "visionOS"]:
    return
```

# Engine Lifecycle and Audio Session

* Keep a strong reference to your `CHHapticEngine` instance for as long as you want haptics to play.
* Connect to the `reset` and `stopped` signals on `CHHapticEngine`. When the app goes to the background or an audio interruption occurs, iOS stops the engine (`stopped` signal). Restart it (`engine.start()` or `engine.start_async(...)`) when returning to the foreground. If the haptic server resets (`reset` signal), recreate any pattern players and custom audio resources, then restart the engine (`CHHapticPattern` instances remain valid).
* If your game plays audio alongside haptics on iOS and you want CoreHaptics to share Godot's `AVAudioSession`, create the engine with `CHHapticEngine.create_with_shared_audio_session()`. If you only play haptic events and want to avoid interfering with game audio, set `engine.plays_haptics_only = true` before calling `start()`.
* The `*_from_url` and `register_audio_resource` methods expect a local filesystem path or `file://` URL and do not resolve Godot virtual paths (`res://` or `user://`). For files under `user://`, convert the path first with `ProjectSettings.globalize_path("user://...")`. For `.ahap` and custom audio files bundled under `res://` (which is packed inside the `.pck` archive on iOS), read the bytes with `FileAccess.get_file_as_bytes("res://...")` and pass them to `CHHapticPattern.create_from_data(...)`, `engine.play_pattern_from_data(...)`, or `engine.register_audio_resource_from_data(...)`.

# Examples

## Playing a sharp transient tap

```gdscript
var engine: CHHapticEngine

func _ready() -> void:
    if OS.get_name() not in ["iOS", "macOS", "visionOS"]:
        return
    if not CHHapticEngine.capabilities_for_hardware().supports_haptics:
        return

    engine = CHHapticEngine.create()
    if engine == null:
        return

    engine.plays_haptics_only = true
    engine.stopped.connect(_on_engine_stopped)
    engine.reset.connect(_on_engine_reset)
    engine.start()

func play_hit_tap(intensity: float = 0.9, sharpness: float = 0.7) -> void:
    if engine == null:
        return
    var params := [
        CHHapticEventParameter.create(CHHapticEventParameter.HAPTIC_INTENSITY, intensity),
        CHHapticEventParameter.create(CHHapticEventParameter.HAPTIC_SHARPNESS, sharpness),
    ]
    var event := CHHapticEvent.create(CHHapticEvent.HAPTIC_TRANSIENT, params, 0.0)
    var pattern := CHHapticPattern.create([event])
    if pattern == null:
        return
    var player := engine.create_player(pattern)
    if player != null:
        player.start_at_time(CHHapticEngine.time_immediate())

func _on_engine_stopped(reason: int) -> void:
    print("Haptic engine stopped, reason: ", reason)

func _on_engine_reset() -> void:
    if engine != null:
        engine.start()
```

## Continuous engine rumble with real-time dynamic modulation

```gdscript
var rumble_player: CHHapticAdvancedPatternPlayer

func start_rumble() -> void:
    var params := [
        CHHapticEventParameter.create(CHHapticEventParameter.HAPTIC_INTENSITY, 0.6),
        CHHapticEventParameter.create(CHHapticEventParameter.HAPTIC_SHARPNESS, 0.2),
    ]
    var event := CHHapticEvent.create(CHHapticEvent.HAPTIC_CONTINUOUS, params, 0.0, 2.0)
    var pattern := CHHapticPattern.create([event])
    if pattern == null:
        return

    rumble_player = engine.create_advanced_player(pattern)
    if rumble_player != null:
        rumble_player.loop_enabled = true
        rumble_player.start_at_time(CHHapticEngine.time_immediate())

func set_rumble_throttle(throttle: float) -> void:
    if rumble_player == null:
        return
    var intensity := CHHapticDynamicParameter.create(
        CHHapticDynamicParameter.HAPTIC_INTENSITY_CONTROL,
        clampf(throttle, 0.0, 1.0),
        0.0
    )
    var sharpness := CHHapticDynamicParameter.create(
        CHHapticDynamicParameter.HAPTIC_SHARPNESS_CONTROL,
        lerpf(-0.5, 0.8, clampf(throttle, 0.0, 1.0)),
        0.0
    )
    rumble_player.send_parameters([intensity, sharpness], CHHapticEngine.time_immediate())
```

## Fade-out explosion using a parameter curve

```gdscript
func play_explosion() -> void:
    var event := CHHapticEvent.create(
        CHHapticEvent.HAPTIC_CONTINUOUS,
        [
            CHHapticEventParameter.create(CHHapticEventParameter.HAPTIC_INTENSITY, 1.0),
            CHHapticEventParameter.create(CHHapticEventParameter.HAPTIC_SHARPNESS, 0.35),
        ],
        0.0,
        0.8
    )
    var curve := CHHapticParameterCurve.create(
        CHHapticDynamicParameter.HAPTIC_INTENSITY_CONTROL,
        [
            CHHapticParameterCurveControlPoint.create(0.0, 1.0),
            CHHapticParameterCurveControlPoint.create(0.2, 0.8),
            CHHapticParameterCurveControlPoint.create(0.8, 0.0),
        ],
        0.0
    )
    var pattern := CHHapticPattern.create_with_curves([event], [curve])
    if pattern != null:
        var player := engine.create_player(pattern)
        if player != null:
            player.start_at_time(CHHapticEngine.time_immediate())
```

## Playing an AHAP file bundled in `res://`

```gdscript
func play_ahap(res_path: String) -> void:
    var bytes := FileAccess.get_file_as_bytes(res_path)
    if bytes.is_empty():
        return
    if not engine.play_pattern_from_data(bytes):
        push_warning("AHAP playback failed: %s" % engine.last_error.message)
```

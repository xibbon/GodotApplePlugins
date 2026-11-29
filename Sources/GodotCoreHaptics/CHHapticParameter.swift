//
//  CHHapticParameter.swift
//  GodotApplePlugins
//

@preconcurrency import SwiftGodotRuntime
import Foundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif

@Godot
public class CHHapticEventParameter: RefCounted, @unchecked Sendable {
    public enum ParameterID: Int, CaseIterable {
        case HAPTIC_INTENSITY = 0
        case HAPTIC_SHARPNESS = 1
        case ATTACK_TIME = 2
        case DECAY_TIME = 3
        case RELEASE_TIME = 4
        case SUSTAINED = 5
        case AUDIO_VOLUME = 6
        case AUDIO_PITCH = 7
        case AUDIO_PAN = 8
        case AUDIO_BRIGHTNESS = 9
    }

    private var _parameterId: ParameterID = .HAPTIC_INTENSITY

    @Export var parameterId: Int {
        get { _parameterId.rawValue }
        set {
            guard let parsed = ParameterID(rawValue: newValue) else {
                GD.pushError("CHHapticEventParameter.parameter_id: invalid ParameterID value \(newValue).")
                return
            }
            _parameterId = parsed
        }
    }

    @Export var value: Float = 0.0

    @Callable
    static func create(parameterId: Int, value: Float) -> CHHapticEventParameter? {
        guard let parsed = ParameterID(rawValue: parameterId) else {
            GD.pushError("CHHapticEventParameter.create: invalid ParameterID value \(parameterId).")
            return nil
        }
        let param = CHHapticEventParameter()
        param._parameterId = parsed
        param.value = value
        return param
    }

    @Callable
    static func parameter_id_string(parameterId: Int) -> String {
        guard let parsed = ParameterID(rawValue: parameterId) else {
            GD.pushError("CHHapticEventParameter.parameter_id_string: invalid ParameterID value \(parameterId).")
            return ""
        }
        #if canImport(CoreHaptics)
        return parsed.toCoreHaptics().rawValue
        #else
        switch parsed {
        case .HAPTIC_INTENSITY: return "HapticIntensity"
        case .HAPTIC_SHARPNESS: return "HapticSharpness"
        case .ATTACK_TIME: return "AttackTime"
        case .DECAY_TIME: return "DecayTime"
        case .RELEASE_TIME: return "ReleaseTime"
        case .SUSTAINED: return "Sustained"
        case .AUDIO_VOLUME: return "AudioVolume"
        case .AUDIO_PITCH: return "AudioPitch"
        case .AUDIO_PAN: return "AudioPan"
        case .AUDIO_BRIGHTNESS: return "AudioBrightness"
        }
        #endif
    }

    #if canImport(CoreHaptics)
    convenience init(parameter: CoreHaptics.CHHapticEventParameter) {
        self.init()
        self._parameterId = ParameterID.fromCoreHaptics(parameter.parameterID)
        self.value = parameter.value
    }

    func toCoreHaptics() -> CoreHaptics.CHHapticEventParameter {
        CoreHaptics.CHHapticEventParameter(parameterID: _parameterId.toCoreHaptics(), value: value)
    }
    #endif
}

#if canImport(CoreHaptics)
extension CHHapticEventParameter.ParameterID {
    func toCoreHaptics() -> CoreHaptics.CHHapticEvent.ParameterID {
        switch self {
        case .HAPTIC_INTENSITY: return .hapticIntensity
        case .HAPTIC_SHARPNESS: return .hapticSharpness
        case .ATTACK_TIME: return .attackTime
        case .DECAY_TIME: return .decayTime
        case .RELEASE_TIME: return .releaseTime
        case .SUSTAINED: return .sustained
        case .AUDIO_VOLUME: return .audioVolume
        case .AUDIO_PITCH: return .audioPitch
        case .AUDIO_PAN: return .audioPan
        case .AUDIO_BRIGHTNESS: return .audioBrightness
        }
    }

    static func fromCoreHaptics(_ id: CoreHaptics.CHHapticEvent.ParameterID) -> CHHapticEventParameter.ParameterID {
        switch id {
        case .hapticIntensity: return .HAPTIC_INTENSITY
        case .hapticSharpness: return .HAPTIC_SHARPNESS
        case .attackTime: return .ATTACK_TIME
        case .decayTime: return .DECAY_TIME
        case .releaseTime: return .RELEASE_TIME
        case .sustained: return .SUSTAINED
        case .audioVolume: return .AUDIO_VOLUME
        case .audioPitch: return .AUDIO_PITCH
        case .audioPan: return .AUDIO_PAN
        case .audioBrightness: return .AUDIO_BRIGHTNESS
        default: return .HAPTIC_INTENSITY
        }
    }
}
#endif

@Godot
public class CHHapticDynamicParameter: RefCounted, @unchecked Sendable {
    public enum ParameterID: Int, CaseIterable {
        case HAPTIC_INTENSITY_CONTROL = 0
        case HAPTIC_SHARPNESS_CONTROL = 1
        case HAPTIC_ATTACK_TIME_CONTROL = 2
        case HAPTIC_DECAY_TIME_CONTROL = 3
        case HAPTIC_RELEASE_TIME_CONTROL = 4
        case AUDIO_VOLUME_CONTROL = 5
        case AUDIO_PAN_CONTROL = 6
        case AUDIO_BRIGHTNESS_CONTROL = 7
        case AUDIO_PITCH_CONTROL = 8
        case AUDIO_ATTACK_TIME_CONTROL = 9
        case AUDIO_DECAY_TIME_CONTROL = 10
        case AUDIO_RELEASE_TIME_CONTROL = 11
    }

    private var _parameterId: ParameterID = .HAPTIC_INTENSITY_CONTROL

    @Export var parameterId: Int {
        get { _parameterId.rawValue }
        set {
            guard let parsed = ParameterID(rawValue: newValue) else {
                GD.pushError("CHHapticDynamicParameter.parameter_id: invalid ParameterID value \(newValue).")
                return
            }
            _parameterId = parsed
        }
    }

    @Export var value: Float = 0.0
    @Export var relativeTime: Double = 0.0

    @Callable
    static func create(parameterId: Int, value: Float, relativeTime: Double = 0.0) -> CHHapticDynamicParameter? {
        guard let parsed = ParameterID(rawValue: parameterId) else {
            GD.pushError("CHHapticDynamicParameter.create: invalid ParameterID value \(parameterId).")
            return nil
        }
        let param = CHHapticDynamicParameter()
        param._parameterId = parsed
        param.value = value
        param.relativeTime = relativeTime
        return param
    }

    @Callable
    static func parameter_id_string(parameterId: Int) -> String {
        guard let parsed = ParameterID(rawValue: parameterId) else {
            GD.pushError("CHHapticDynamicParameter.parameter_id_string: invalid ParameterID value \(parameterId).")
            return ""
        }
        #if canImport(CoreHaptics)
        return parsed.toCoreHaptics().rawValue
        #else
        switch parsed {
        case .HAPTIC_INTENSITY_CONTROL: return "HapticIntensityControl"
        case .HAPTIC_SHARPNESS_CONTROL: return "HapticSharpnessControl"
        case .HAPTIC_ATTACK_TIME_CONTROL: return "HapticAttackTimeControl"
        case .HAPTIC_DECAY_TIME_CONTROL: return "HapticDecayTimeControl"
        case .HAPTIC_RELEASE_TIME_CONTROL: return "HapticReleaseTimeControl"
        case .AUDIO_VOLUME_CONTROL: return "AudioVolumeControl"
        case .AUDIO_PAN_CONTROL: return "AudioPanControl"
        case .AUDIO_BRIGHTNESS_CONTROL: return "AudioBrightnessControl"
        case .AUDIO_PITCH_CONTROL: return "AudioPitchControl"
        case .AUDIO_ATTACK_TIME_CONTROL: return "AudioAttackTimeControl"
        case .AUDIO_DECAY_TIME_CONTROL: return "AudioDecayTimeControl"
        case .AUDIO_RELEASE_TIME_CONTROL: return "AudioReleaseTimeControl"
        }
        #endif
    }

    #if canImport(CoreHaptics)
    convenience init(parameter: CoreHaptics.CHHapticDynamicParameter) {
        self.init()
        self._parameterId = ParameterID.fromCoreHaptics(parameter.parameterID)
        self.value = parameter.value
        self.relativeTime = parameter.relativeTime
    }

    func toCoreHaptics() -> CoreHaptics.CHHapticDynamicParameter {
        CoreHaptics.CHHapticDynamicParameter(
            parameterID: _parameterId.toCoreHaptics(),
            value: value,
            relativeTime: relativeTime
        )
    }
    #endif
}

#if canImport(CoreHaptics)
extension CHHapticDynamicParameter.ParameterID {
    func toCoreHaptics() -> CoreHaptics.CHHapticDynamicParameter.ID {
        switch self {
        case .HAPTIC_INTENSITY_CONTROL: return .hapticIntensityControl
        case .HAPTIC_SHARPNESS_CONTROL: return .hapticSharpnessControl
        case .HAPTIC_ATTACK_TIME_CONTROL: return .hapticAttackTimeControl
        case .HAPTIC_DECAY_TIME_CONTROL: return .hapticDecayTimeControl
        case .HAPTIC_RELEASE_TIME_CONTROL: return .hapticReleaseTimeControl
        case .AUDIO_VOLUME_CONTROL: return .audioVolumeControl
        case .AUDIO_PAN_CONTROL: return .audioPanControl
        case .AUDIO_BRIGHTNESS_CONTROL: return .audioBrightnessControl
        case .AUDIO_PITCH_CONTROL: return .audioPitchControl
        case .AUDIO_ATTACK_TIME_CONTROL: return .audioAttackTimeControl
        case .AUDIO_DECAY_TIME_CONTROL: return .audioDecayTimeControl
        case .AUDIO_RELEASE_TIME_CONTROL: return .audioReleaseTimeControl
        }
    }

    static func fromCoreHaptics(_ id: CoreHaptics.CHHapticDynamicParameter.ID) -> CHHapticDynamicParameter.ParameterID {
        switch id {
        case .hapticIntensityControl: return .HAPTIC_INTENSITY_CONTROL
        case .hapticSharpnessControl: return .HAPTIC_SHARPNESS_CONTROL
        case .hapticAttackTimeControl: return .HAPTIC_ATTACK_TIME_CONTROL
        case .hapticDecayTimeControl: return .HAPTIC_DECAY_TIME_CONTROL
        case .hapticReleaseTimeControl: return .HAPTIC_RELEASE_TIME_CONTROL
        case .audioVolumeControl: return .AUDIO_VOLUME_CONTROL
        case .audioPanControl: return .AUDIO_PAN_CONTROL
        case .audioBrightnessControl: return .AUDIO_BRIGHTNESS_CONTROL
        case .audioPitchControl: return .AUDIO_PITCH_CONTROL
        case .audioAttackTimeControl: return .AUDIO_ATTACK_TIME_CONTROL
        case .audioDecayTimeControl: return .AUDIO_DECAY_TIME_CONTROL
        case .audioReleaseTimeControl: return .AUDIO_RELEASE_TIME_CONTROL
        default: return .HAPTIC_INTENSITY_CONTROL
        }
    }
}
#endif

@Godot
public class CHHapticParameterCurveControlPoint: RefCounted, @unchecked Sendable {
    @Export var relativeTime: Double = 0.0
    @Export var value: Float = 0.0

    @Callable
    static func create(relativeTime: Double, value: Float) -> CHHapticParameterCurveControlPoint {
        let point = CHHapticParameterCurveControlPoint()
        point.relativeTime = relativeTime
        point.value = value
        return point
    }

    #if canImport(CoreHaptics)
    convenience init(point: CoreHaptics.CHHapticParameterCurve.ControlPoint) {
        self.init()
        self.relativeTime = point.relativeTime
        self.value = point.value
    }

    func toCoreHaptics() -> CoreHaptics.CHHapticParameterCurve.ControlPoint {
        CoreHaptics.CHHapticParameterCurve.ControlPoint(relativeTime: relativeTime, value: value)
    }
    #endif
}

@Godot
public class CHHapticParameterCurve: RefCounted, @unchecked Sendable {
    private var _parameterId: CHHapticDynamicParameter.ParameterID = .HAPTIC_INTENSITY_CONTROL

    @Export var parameterId: Int {
        get { _parameterId.rawValue }
        set {
            guard let parsed = CHHapticDynamicParameter.ParameterID(rawValue: newValue) else {
                GD.pushError("CHHapticParameterCurve.parameter_id: invalid ParameterID value \(newValue).")
                return
            }
            _parameterId = parsed
        }
    }

    @Export var relativeTime: Double = 0.0
    @Export var controlPoints: VariantArray = VariantArray()

    @Callable
    static func create(
        parameterId: Int,
        controlPoints: VariantArray,
        relativeTime: Double = 0.0
    ) -> CHHapticParameterCurve? {
        guard let parsed = CHHapticDynamicParameter.ParameterID(rawValue: parameterId) else {
            GD.pushError("CHHapticParameterCurve.create: invalid ParameterID value \(parameterId).")
            return nil
        }
        do {
            try validateControlPoints(controlPoints)
        } catch {
            GD.pushError("CHHapticParameterCurve.create: \(error.localizedDescription)")
            return nil
        }
        let curve = CHHapticParameterCurve()
        curve._parameterId = parsed
        curve.controlPoints = controlPoints
        curve.relativeTime = relativeTime
        return curve
    }

    static func validateControlPoints(_ points: VariantArray) throws {
        for (index, item) in points.enumerated() {
            guard item?.asObject(CHHapticParameterCurveControlPoint.self) != nil else {
                throw CoreHapticsValidationError.invalidCode(
                    .BAD_PARAMETER_ENTRY,
                    "Expected CHHapticParameterCurveControlPoint at index \(index)."
                )
            }
        }
    }

    #if canImport(CoreHaptics)
    func toCoreHaptics() throws -> CoreHaptics.CHHapticParameterCurve {
        var nativePoints: [CoreHaptics.CHHapticParameterCurve.ControlPoint] = []
        nativePoints.reserveCapacity(controlPoints.count)
        for (index, item) in controlPoints.enumerated() {
            guard let point = item?.asObject(CHHapticParameterCurveControlPoint.self) else {
                throw CoreHapticsValidationError.invalidCode(
                    .BAD_PARAMETER_ENTRY,
                    "Expected CHHapticParameterCurveControlPoint at index \(index)."
                )
            }
            nativePoints.append(point.toCoreHaptics())
        }
        return CoreHaptics.CHHapticParameterCurve(
            parameterID: _parameterId.toCoreHaptics(),
            controlPoints: nativePoints,
            relativeTime: relativeTime
        )
    }
    #endif
}

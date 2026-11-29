//
//  CHHapticEvent.swift
//  GodotApplePlugins
//

@preconcurrency import SwiftGodotRuntime
import Foundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif

@Godot
public class CHHapticEvent: RefCounted, @unchecked Sendable {
    public enum EventType: Int, CaseIterable {
        case HAPTIC_TRANSIENT = 0
        case HAPTIC_CONTINUOUS = 1
        case AUDIO_CONTINUOUS = 2
        case AUDIO_CUSTOM = 3
    }

    private var _type: EventType = .HAPTIC_TRANSIENT

    @Export var type: Int {
        get { _type.rawValue }
        set {
            guard let parsed = EventType(rawValue: newValue) else {
                GD.pushError("CHHapticEvent.type: invalid EventType value \(newValue).")
                return
            }
            _type = parsed
        }
    }

    @Export var eventParameters: VariantArray = VariantArray()
    @Export var relativeTime: Double = 0.0
    @Export var duration: Double = 0.0
    @Export var audioResourceId: Int = 0

    @Callable
    static func create(
        eventType: Int,
        parameters: VariantArray,
        relativeTime: Double,
        duration: Double = 0.0
    ) -> CHHapticEvent? {
        guard let parsed = EventType(rawValue: eventType) else {
            GD.pushError("CHHapticEvent.create: invalid EventType value \(eventType).")
            return nil
        }
        do {
            try validateEventParameters(parameters)
        } catch {
            GD.pushError("CHHapticEvent.create: \(error.localizedDescription)")
            return nil
        }
        let event = CHHapticEvent()
        event._type = parsed
        event.eventParameters = parameters
        event.relativeTime = relativeTime
        event.duration = duration
        event.audioResourceId = 0
        return event
    }

    @Callable
    static func create_audio_custom(
        resourceId: Int,
        parameters: VariantArray,
        relativeTime: Double,
        duration: Double = 0.0
    ) -> CHHapticEvent? {
        guard resourceId > 0 else {
            GD.pushError("CHHapticEvent.create_audio_custom: resourceId must be greater than 0.")
            return nil
        }
        do {
            try validateEventParameters(parameters)
        } catch {
            GD.pushError("CHHapticEvent.create_audio_custom: \(error.localizedDescription)")
            return nil
        }
        let event = CHHapticEvent()
        event._type = .AUDIO_CUSTOM
        event.eventParameters = parameters
        event.relativeTime = relativeTime
        event.duration = duration
        event.audioResourceId = resourceId
        return event
    }

    @Callable
    static func event_type_string(eventType: Int) -> String {
        guard let parsed = EventType(rawValue: eventType) else {
            GD.pushError("CHHapticEvent.event_type_string: invalid EventType value \(eventType).")
            return ""
        }
        #if canImport(CoreHaptics)
        return parsed.toCoreHaptics().rawValue
        #else
        switch parsed {
        case .HAPTIC_TRANSIENT: return "HapticTransient"
        case .HAPTIC_CONTINUOUS: return "HapticContinuous"
        case .AUDIO_CONTINUOUS: return "AudioContinuous"
        case .AUDIO_CUSTOM: return "AudioCustom"
        }
        #endif
    }

    static func validateEventParameters(_ parameters: VariantArray) throws {
        for (index, item) in parameters.enumerated() {
            guard item?.asObject(CHHapticEventParameter.self) != nil else {
                throw CoreHapticsValidationError.invalidCode(
                    .BAD_PARAMETER_ENTRY,
                    "Expected CHHapticEventParameter at index \(index)."
                )
            }
        }
    }

    #if canImport(CoreHaptics)
    func toCoreHaptics() throws -> CoreHaptics.CHHapticEvent {
        var nativeParams: [CoreHaptics.CHHapticEventParameter] = []
        nativeParams.reserveCapacity(eventParameters.count)
        for (index, item) in eventParameters.enumerated() {
            guard let param = item?.asObject(CHHapticEventParameter.self) else {
                throw CoreHapticsValidationError.invalidCode(
                    .BAD_PARAMETER_ENTRY,
                    "Expected CHHapticEventParameter at index \(index)."
                )
            }
            nativeParams.append(param.toCoreHaptics())
        }
        if _type == .AUDIO_CUSTOM {
            guard audioResourceId > 0 else {
                throw CoreHapticsValidationError.invalidCode(
                    .INVALID_AUDIO_RESOURCE,
                    "AUDIO_CUSTOM event requires a positive audio_resource_id."
                )
            }
            let resId = CoreHaptics.CHHapticAudioResourceID(audioResourceId)
            if duration > 0.0 {
                return CoreHaptics.CHHapticEvent(
                    audioResourceID: resId,
                    parameters: nativeParams,
                    relativeTime: relativeTime,
                    duration: duration
                )
            }
            return CoreHaptics.CHHapticEvent(
                audioResourceID: resId,
                parameters: nativeParams,
                relativeTime: relativeTime
            )
        }
        let nativeType = _type.toCoreHaptics()
        if duration > 0.0 || _type == .HAPTIC_CONTINUOUS || _type == .AUDIO_CONTINUOUS {
            return CoreHaptics.CHHapticEvent(
                eventType: nativeType,
                parameters: nativeParams,
                relativeTime: relativeTime,
                duration: duration
            )
        }
        return CoreHaptics.CHHapticEvent(
            eventType: nativeType,
            parameters: nativeParams,
            relativeTime: relativeTime
        )
    }
    #endif
}

#if canImport(CoreHaptics)
extension CHHapticEvent.EventType {
    func toCoreHaptics() -> CoreHaptics.CHHapticEvent.EventType {
        switch self {
        case .HAPTIC_TRANSIENT: return .hapticTransient
        case .HAPTIC_CONTINUOUS: return .hapticContinuous
        case .AUDIO_CONTINUOUS: return .audioContinuous
        case .AUDIO_CUSTOM: return .audioCustom
        }
    }
}
#endif

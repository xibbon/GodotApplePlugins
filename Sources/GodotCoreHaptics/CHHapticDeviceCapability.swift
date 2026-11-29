//
//  CHHapticDeviceCapability.swift
//  GodotApplePlugins
//

@preconcurrency import SwiftGodotRuntime
import Foundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif

@Godot
public class CHHapticParameterAttributes: RefCounted, @unchecked Sendable {
    @Export var minValue: Float = 0.0
    @Export var maxValue: Float = 0.0
    @Export var defaultValue: Float = 0.0

    #if canImport(CoreHaptics)
    convenience init(attributes: any CoreHaptics.CHHapticParameterAttributes) {
        self.init()
        self.minValue = attributes.minValue
        self.maxValue = attributes.maxValue
        self.defaultValue = attributes.defaultValue
    }
    #endif
}

@Godot
public class CHHapticDeviceCapability: RefCounted, @unchecked Sendable {
    #if canImport(CoreHaptics)
    private var capability: (any CoreHaptics.CHHapticDeviceCapability)?

    convenience init(capability: any CoreHaptics.CHHapticDeviceCapability) {
        self.init()
        self.capability = capability
    }
    #endif

    private var _lastError: CHHapticError?

    @Export var lastError: CHHapticError? {
        _lastError
    }

    @Export var supportsHaptics: Bool {
        #if canImport(CoreHaptics)
        return capability?.supportsHaptics ?? false
        #else
        return false
        #endif
    }

    @Export var supportsAudio: Bool {
        #if canImport(CoreHaptics)
        return capability?.supportsAudio ?? false
        #else
        return false
        #endif
    }

    @Callable
    func attributes_for_event_parameter(
        parameterId: Int,
        eventType: Int
    ) -> CHHapticParameterAttributes? {
        guard let parsedParameter = CHHapticEventParameter.ParameterID(rawValue: parameterId) else {
            let err = CHHapticError(
                code: .INVALID_PARAMETER_TYPE,
                message: "Invalid CHHapticEventParameter.ParameterID value \(parameterId)."
            )
            _lastError = err
            GD.pushError("CHHapticDeviceCapability.attributes_for_event_parameter: \(err.message)")
            return nil
        }
        guard let parsedEventType = CHHapticEvent.EventType(rawValue: eventType) else {
            let err = CHHapticError(
                code: .INVALID_EVENT_TYPE,
                message: "Invalid CHHapticEvent.EventType value \(eventType)."
            )
            _lastError = err
            GD.pushError("CHHapticDeviceCapability.attributes_for_event_parameter: \(err.message)")
            return nil
        }
        #if canImport(CoreHaptics)
        guard let capability else {
            _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "Haptic device capabilities are not initialized.")
            return nil
        }
        do {
            let attrs = try capability.attributes(
                forEventParameter: parsedParameter.toCoreHaptics(),
                eventType: parsedEventType.toCoreHaptics()
            )
            _lastError = nil
            return CHHapticParameterAttributes(attributes: attrs)
        } catch {
            _lastError = CHHapticError(error: error)
            return nil
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return nil
        #endif
    }

    @Callable
    func attributes_for_dynamic_parameter(
        parameterId: Int
    ) -> CHHapticParameterAttributes? {
        guard let parsedParameter = CHHapticDynamicParameter.ParameterID(rawValue: parameterId) else {
            let err = CHHapticError(
                code: .INVALID_PARAMETER_TYPE,
                message: "Invalid CHHapticDynamicParameter.ParameterID value \(parameterId)."
            )
            _lastError = err
            GD.pushError("CHHapticDeviceCapability.attributes_for_dynamic_parameter: \(err.message)")
            return nil
        }
        #if canImport(CoreHaptics)
        guard let capability else {
            _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "Haptic device capabilities are not initialized.")
            return nil
        }
        do {
            let attrs = try capability.attributes(forDynamicParameter: parsedParameter.toCoreHaptics())
            _lastError = nil
            return CHHapticParameterAttributes(attributes: attrs)
        } catch {
            _lastError = CHHapticError(error: error)
            return nil
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return nil
        #endif
    }
}

//
//  CHHapticPattern.swift
//  GodotApplePlugins
//

@preconcurrency import SwiftGodotRuntime
import Foundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif

@Godot
public class CHHapticPattern: RefCounted, @unchecked Sendable {
    #if canImport(CoreHaptics)
    var pattern: CoreHaptics.CHHapticPattern?

    convenience init(pattern: CoreHaptics.CHHapticPattern) {
        self.init()
        self.pattern = pattern
    }
    #endif

    private var _lastError: CHHapticError?

    @Export var lastError: CHHapticError? {
        _lastError
    }

    @Export var isReady: Bool {
        #if canImport(CoreHaptics)
        return pattern != nil
        #else
        return false
        #endif
    }

    @Export var duration: Double {
        #if canImport(CoreHaptics)
        return pattern?.duration ?? 0.0
        #else
        return 0.0
        #endif
    }

    @Callable
    static func create(events: VariantArray, parameters: VariantArray = VariantArray()) -> CHHapticPattern? {
        #if canImport(CoreHaptics)
        do {
            let nativeEvents = try unwrapEvents(events)
            let nativeParams = try unwrapDynamicParameters(parameters)
            let native = try CoreHaptics.CHHapticPattern(events: nativeEvents, parameters: nativeParams)
            return CHHapticPattern(pattern: native)
        } catch {
            GD.pushError("CHHapticPattern.create failed: \(error.localizedDescription)")
            return nil
        }
        #else
        GD.pushError("CoreHaptics is not available on this platform.")
        return nil
        #endif
    }

    @Callable
    static func create_with_curves(events: VariantArray, parameterCurves: VariantArray) -> CHHapticPattern? {
        #if canImport(CoreHaptics)
        do {
            let nativeEvents = try unwrapEvents(events)
            let nativeCurves = try unwrapParameterCurves(parameterCurves)
            let native = try CoreHaptics.CHHapticPattern(events: nativeEvents, parameterCurves: nativeCurves)
            return CHHapticPattern(pattern: native)
        } catch {
            GD.pushError("CHHapticPattern.create_with_curves failed: \(error.localizedDescription)")
            return nil
        }
        #else
        GD.pushError("CoreHaptics is not available on this platform.")
        return nil
        #endif
    }

    @Callable
    static func create_from_dictionary(patternDict: VariantDictionary) -> CHHapticPattern? {
        #if canImport(CoreHaptics)
        guard let converted = CoreHapticsBridge.patternDictionary(from: patternDict) else {
            GD.pushError("CHHapticPattern.create_from_dictionary failed: dictionary contains unsupported types.")
            return nil
        }
        do {
            let native = try CoreHaptics.CHHapticPattern(dictionary: converted)
            return CHHapticPattern(pattern: native)
        } catch {
            GD.pushError("CHHapticPattern.create_from_dictionary failed: \(error.localizedDescription)")
            return nil
        }
        #else
        GD.pushError("CoreHaptics is not available on this platform.")
        return nil
        #endif
    }

    @Callable
    static func create_from_url(pathOrUrl: String) -> CHHapticPattern? {
        #if canImport(CoreHaptics)
        do {
            let (_, rawData) = try CoreHapticsBridge.readFileData(from: pathOrUrl)
            let stringDict = try CoreHapticsBridge.parseAHAPJSONObject(from: rawData)
            let keyedDict = CoreHapticsBridge.patternDictionary(fromJSONObject: stringDict)
            let native = try CoreHaptics.CHHapticPattern(dictionary: keyedDict)
            return CHHapticPattern(pattern: native)
        } catch {
            GD.pushError("CHHapticPattern.create_from_url failed: \(error.localizedDescription)")
            return nil
        }
        #else
        GD.pushError("CoreHaptics is not available on this platform.")
        return nil
        #endif
    }

    @Callable
    static func create_from_data(data: PackedByteArray) -> CHHapticPattern? {
        #if canImport(CoreHaptics)
        do {
            let rawData = Data(Array(data))
            let stringDict = try CoreHapticsBridge.parseAHAPJSONObject(from: rawData)
            let keyedDict = CoreHapticsBridge.patternDictionary(fromJSONObject: stringDict)
            let native = try CoreHaptics.CHHapticPattern(dictionary: keyedDict)
            return CHHapticPattern(pattern: native)
        } catch {
            GD.pushError("CHHapticPattern.create_from_data failed: \(error.localizedDescription)")
            return nil
        }
        #else
        GD.pushError("CoreHaptics is not available on this platform.")
        return nil
        #endif
    }

    @Callable
    func export_dictionary() -> VariantDictionary {
        #if canImport(CoreHaptics)
        guard let pattern else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_DATA, message: "Pattern is not initialized.")
            return VariantDictionary()
        }
        do {
            let dict = try pattern.exportDictionary()
            _lastError = nil
            return CoreHapticsBridge.patternDictionaryToGodot(dict)
        } catch {
            _lastError = CHHapticError(error: error)
            return VariantDictionary()
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return VariantDictionary()
        #endif
    }

    @Callable
    func export_data() -> PackedByteArray {
        #if canImport(CoreHaptics)
        guard let pattern else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_DATA, message: "Pattern is not initialized.")
            return PackedByteArray()
        }
        do {
            let dict = try pattern.exportDictionary()
            var stringDict: [String: Any] = [:]
            for (k, v) in dict {
                stringDict[k.rawValue] = v
            }
            guard !CoreHapticsBridge.containsNonFiniteNumber(stringDict),
                  JSONSerialization.isValidJSONObject(stringDict) else {
                _lastError = CHHapticError(
                    code: .INVALID_PATTERN_DATA,
                    message: "Pattern contains values that cannot be serialized to JSON (such as NaN or infinity)."
                )
                return PackedByteArray()
            }
            let jsonData = try JSONSerialization.data(withJSONObject: stringDict, options: [.sortedKeys])
            _lastError = nil
            return PackedByteArray(Array(jsonData))
        } catch {
            _lastError = CHHapticError(error: error)
            return PackedByteArray()
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return PackedByteArray()
        #endif
    }

    #if canImport(CoreHaptics)
    private static func unwrapEvents(_ events: VariantArray) throws -> [CoreHaptics.CHHapticEvent] {
        var result: [CoreHaptics.CHHapticEvent] = []
        result.reserveCapacity(events.count)
        for (index, item) in events.enumerated() {
            guard let event = item?.asObject(CHHapticEvent.self) else {
                throw CoreHapticsValidationError.invalidCode(
                    .BAD_EVENT_ENTRY,
                    "Expected CHHapticEvent at index \(index)."
                )
            }
            result.append(try event.toCoreHaptics())
        }
        return result
    }

    private static func unwrapDynamicParameters(_ parameters: VariantArray) throws -> [CoreHaptics.CHHapticDynamicParameter] {
        var result: [CoreHaptics.CHHapticDynamicParameter] = []
        result.reserveCapacity(parameters.count)
        for (index, item) in parameters.enumerated() {
            guard let param = item?.asObject(CHHapticDynamicParameter.self) else {
                throw CoreHapticsValidationError.invalidCode(
                    .BAD_PARAMETER_ENTRY,
                    "Expected CHHapticDynamicParameter at index \(index)."
                )
            }
            result.append(param.toCoreHaptics())
        }
        return result
    }

    private static func unwrapParameterCurves(_ curves: VariantArray) throws -> [CoreHaptics.CHHapticParameterCurve] {
        var result: [CoreHaptics.CHHapticParameterCurve] = []
        result.reserveCapacity(curves.count)
        for (index, item) in curves.enumerated() {
            guard let curve = item?.asObject(CHHapticParameterCurve.self) else {
                throw CoreHapticsValidationError.invalidCode(
                    .BAD_PARAMETER_ENTRY,
                    "Expected CHHapticParameterCurve at index \(index)."
                )
            }
            result.append(try curve.toCoreHaptics())
        }
        return result
    }
    #endif
}

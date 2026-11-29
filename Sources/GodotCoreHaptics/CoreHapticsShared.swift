//
//  CoreHapticsShared.swift
//  GodotApplePlugins
//

@preconcurrency import SwiftGodotRuntime
import Foundation
import CoreFoundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif

enum CoreHapticsValidationError: Error, LocalizedError {
    case invalidCode(CHHapticError.Code, String)

    var errorDescription: String? {
        switch self {
        case .invalidCode(_, let message):
            return message
        }
    }

    var hapticCode: CHHapticError.Code {
        switch self {
        case .invalidCode(let code, _):
            return code
        }
    }

    func toHapticError() -> CHHapticError {
        switch self {
        case .invalidCode(let code, let message):
            return CHHapticError(code: code, message: message)
        }
    }
}

enum CoreHapticsBridge {
    static func resolveFileURL(_ pathOrUrl: String) -> URL? {
        let trimmed = pathOrUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let url = URL(string: trimmed), url.isFileURL {
            return url
        }
        return URL(fileURLWithPath: trimmed)
    }

    static func readFileData(from pathOrUrl: String) throws -> (url: URL, data: Data) {
        guard let url = resolveFileURL(pathOrUrl) else {
            throw CoreHapticsValidationError.invalidCode(.FILE_NOT_FOUND, "Invalid file path or URL: '\(pathOrUrl)'.")
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            throw CoreHapticsValidationError.invalidCode(.FILE_NOT_FOUND, "File not found: '\(url.path)'.")
        }
        do {
            let data = try Data(contentsOf: url)
            return (url, data)
        } catch {
            throw error
        }
    }

    static func parseAHAPJSONObject(from rawData: Data) throws -> [String: Any] {
        guard !rawData.isEmpty else {
            throw CoreHapticsValidationError.invalidCode(.INVALID_PATTERN_DATA, "AHAP pattern data is empty.")
        }
        let json: Any
        do {
            json = try JSONSerialization.jsonObject(with: rawData, options: [])
        } catch {
            throw CoreHapticsValidationError.invalidCode(
                .INVALID_PATTERN_DATA,
                "Invalid AHAP JSON data: \(error.localizedDescription)"
            )
        }
        guard let stringDict = json as? [String: Any] else {
            throw CoreHapticsValidationError.invalidCode(
                .INVALID_PATTERN_DICTIONARY,
                "AHAP payload must be a JSON object at the top level."
            )
        }
        return stringDict
    }

    static func containsNonFiniteNumber(_ value: Any) -> Bool {
        switch value {
        case let d as Double:
            return !d.isFinite
        case let f as Float:
            return !f.isFinite
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return false
            }
            let d = number.doubleValue
            return !d.isFinite
        case let array as [Any]:
            return array.contains(where: containsNonFiniteNumber)
        case let dict as [String: Any]:
            return dict.values.contains(where: containsNonFiniteNumber)
        default:
            return false
        }
    }

    static func toFoundation(_ value: Variant?, depth: Int = 0) -> Any? {
        guard let value, depth <= 64 else { return nil }
        switch value.gtype {
        case .bool:
            return Bool(value)
        case .int:
            return Int64(value)
        case .float:
            return Double(value)
        case .string:
            return String(value)
        case .packedByteArray:
            guard let bytes = PackedByteArray(value) else { return nil }
            return Data(Array(bytes))
        case .array:
            guard depth < 64, let array = VariantArray(value) else { return nil }
            var result: [Any] = []
            for element in array {
                guard let converted = toFoundation(element, depth: depth + 1) else { return nil }
                result.append(converted)
            }
            return result
        case .dictionary:
            guard depth < 64, let dictionary = VariantDictionary(value) else { return nil }
            var result: [String: Any] = [:]
            for key in dictionary.keys() {
                guard let key, key.gtype == .string, let name = String(key),
                      let converted = toFoundation(dictionary[key], depth: depth + 1) else { return nil }
                result[name] = converted
            }
            return result
        default:
            return nil
        }
    }

    static func toGodot(_ value: Any) -> Variant? {
        switch value {
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return Variant(number.boolValue)
            }
            switch String(cString: number.objCType) {
            case "f", "d":
                return Variant(number.doubleValue)
            default:
                return Variant(number.int64Value)
            }
        case let string as String:
            return Variant(string)
        case let data as Data:
            return Variant(PackedByteArray(Array(data)))
        case let array as [Any]:
            return Variant(arrayToGodot(array))
        case let dictionary as [String: Any]:
            return Variant(dictionaryToGodot(dictionary))
        #if canImport(CoreHaptics)
        case let patternDict as [CoreHaptics.CHHapticPattern.Key: Any]:
            let result = VariantDictionary()
            for (key, val) in patternDict {
                result[key.rawValue] = toGodot(val)
            }
            return Variant(result)
        #endif
        default:
            return nil
        }
    }

    static func arrayToGodot(_ values: [Any]) -> VariantArray {
        let result = VariantArray()
        for value in values {
            result.append(toGodot(value))
        }
        return result
    }

    static func dictionaryToGodot(_ values: [String: Any]) -> VariantDictionary {
        let result = VariantDictionary()
        for (key, value) in values {
            result[key] = toGodot(value)
        }
        return result
    }

    static func wrapError(_ error: Error) -> CHHapticError {
        if let validationError = error as? CoreHapticsValidationError {
            return validationError.toHapticError()
        }
        return CHHapticError(error: error)
    }

    #if canImport(CoreHaptics)
    static func patternDictionary(from dictionary: VariantDictionary) -> [CoreHaptics.CHHapticPattern.Key: Any]? {
        var result: [CoreHaptics.CHHapticPattern.Key: Any] = [:]
        for key in dictionary.keys() {
            guard let key, key.gtype == .string, let name = String(key),
                  let converted = toFoundation(dictionary[key], depth: 1) else {
                return nil
            }
            result[CoreHaptics.CHHapticPattern.Key(rawValue: name)] = converted
        }
        return result
    }

    static func patternDictionary(fromJSONObject stringDict: [String: Any]) -> [CoreHaptics.CHHapticPattern.Key: Any] {
        var keyedDict: [CoreHaptics.CHHapticPattern.Key: Any] = [:]
        for (k, v) in stringDict {
            keyedDict[CoreHaptics.CHHapticPattern.Key(rawValue: k)] = v
        }
        return keyedDict
    }

    static func patternDictionaryToGodot(_ dictionary: [CoreHaptics.CHHapticPattern.Key: Any]) -> VariantDictionary {
        let result = VariantDictionary()
        for (key, value) in dictionary {
            result[key.rawValue] = toGodot(value)
        }
        return result
    }
    #endif
}

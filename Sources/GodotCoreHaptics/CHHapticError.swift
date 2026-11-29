//
//  CHHapticError.swift
//  GodotApplePlugins
//

@preconcurrency import SwiftGodotRuntime
import Foundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif

@Godot
public class CHHapticError: RefCounted, @unchecked Sendable {
    public enum Code: Int, CaseIterable, Sendable {
        case OK = 0
        case ENGINE_NOT_RUNNING = -4805
        case OPERATION_NOT_PERMITTED = -4806
        case ENGINE_START_TIMEOUT = -4808
        case NOT_SUPPORTED = -4809
        case SERVER_INIT_FAILED = -4810
        case SERVER_INTERRUPTED = -4811
        case INVALID_PATTERN_PLAYER = -4812
        case INVALID_PATTERN_DATA = -4813
        case INVALID_PATTERN_DICTIONARY = -4814
        case INVALID_AUDIO_SESSION = -4815
        case INVALID_ENGINE_PARAMETER = -4816
        case INVALID_PARAMETER_TYPE = -4820
        case INVALID_EVENT_TYPE = -4821
        case INVALID_EVENT_TIME = -4822
        case INVALID_EVENT_DURATION = -4823
        case INVALID_AUDIO_RESOURCE = -4824
        case RESOURCE_NOT_AVAILABLE = -4825
        case BAD_EVENT_ENTRY = -4830
        case BAD_PARAMETER_ENTRY = -4831
        case INVALID_TIME = -4840
        case FILE_NOT_FOUND = -4851
        case INSUFFICIENT_POWER = -4897
        case UNKNOWN_ERROR = -4898
        case MEMORY_ERROR = -4899
    }

    @Export var code: Int = 0
    @Export var message: String = ""
    @Export var domain: String = ""

    convenience init(code: Code, message: String, domain: String = "com.apple.CoreHaptics") {
        self.init()
        self.code = code.rawValue
        self.message = message
        self.domain = domain
    }

    convenience init(error: Error) {
        self.init()
        let nsError = error as NSError
        self.message = error.localizedDescription
        self.domain = nsError.domain
        self.code = Self.mapCode(error)
    }

    static func from(_ error: Error?) -> Variant? {
        guard let error else { return nil }
        return Variant(CHHapticError(error: error))
    }

    static func mapCode(_ error: Error) -> Int {
        let nsError = error as NSError
        #if canImport(CoreHaptics)
        if let chError = error as? CoreHaptics.CHHapticError {
            return chError.code.rawValue
        }
        #endif
        return nsError.code
    }
}

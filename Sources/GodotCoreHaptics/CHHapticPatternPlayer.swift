//
//  CHHapticPatternPlayer.swift
//  GodotApplePlugins
//

@preconcurrency import SwiftGodotRuntime
import Foundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif

@Godot
public class CHHapticPatternPlayer: RefCounted, @unchecked Sendable {
    #if canImport(CoreHaptics)
    var player: (any CoreHaptics.CHHapticPatternPlayer)?

    convenience init(player: any CoreHaptics.CHHapticPatternPlayer) {
        self.init()
        self.player = player
    }
    #endif

    var _lastError: CHHapticError?

    @Export var lastError: CHHapticError? {
        _lastError
    }

    @Export var isMuted: Bool {
        get {
            #if canImport(CoreHaptics)
            return player?.isMuted ?? false
            #else
            return false
            #endif
        }
        set {
            #if canImport(CoreHaptics)
            player?.isMuted = newValue
            #endif
        }
    }

    @Callable
    func start_at_time(time: Double = 0.0) -> Bool {
        #if canImport(CoreHaptics)
        guard let player else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_PLAYER, message: "Pattern player is not initialized.")
            return false
        }
        do {
            try player.start(atTime: time)
            _lastError = nil
            return true
        } catch {
            _lastError = CHHapticError(error: error)
            return false
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return false
        #endif
    }

    @Callable
    func stop_at_time(time: Double = 0.0) -> Bool {
        #if canImport(CoreHaptics)
        guard let player else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_PLAYER, message: "Pattern player is not initialized.")
            return false
        }
        do {
            try player.stop(atTime: time)
            _lastError = nil
            return true
        } catch {
            _lastError = CHHapticError(error: error)
            return false
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return false
        #endif
    }

    @Callable
    func send_parameters(parameters: VariantArray, atTime: Double = 0.0) -> Bool {
        #if canImport(CoreHaptics)
        guard let player else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_PLAYER, message: "Pattern player is not initialized.")
            return false
        }
        var nativeParams: [CoreHaptics.CHHapticDynamicParameter] = []
        nativeParams.reserveCapacity(parameters.count)
        for (index, item) in parameters.enumerated() {
            guard let param = item?.asObject(CHHapticDynamicParameter.self) else {
                let err = CHHapticError(
                    code: .BAD_PARAMETER_ENTRY,
                    message: "Expected CHHapticDynamicParameter at index \(index)."
                )
                _lastError = err
                GD.pushError("CHHapticPatternPlayer.send_parameters: \(err.message)")
                return false
            }
            nativeParams.append(param.toCoreHaptics())
        }
        do {
            try player.sendParameters(nativeParams, atTime: atTime)
            _lastError = nil
            return true
        } catch {
            _lastError = CHHapticError(error: error)
            return false
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return false
        #endif
    }

    @Callable
    func schedule_parameter_curve(parameterCurve: CHHapticParameterCurve, atTime: Double = 0.0) -> Bool {
        #if canImport(CoreHaptics)
        guard let player else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_PLAYER, message: "Pattern player is not initialized.")
            return false
        }
        do {
            let nativeCurve = try parameterCurve.toCoreHaptics()
            try player.scheduleParameterCurve(nativeCurve, atTime: atTime)
            _lastError = nil
            return true
        } catch {
            let err = CoreHapticsBridge.wrapError(error)
            _lastError = err
            if error is CoreHapticsValidationError {
                GD.pushError("CHHapticPatternPlayer.schedule_parameter_curve: \(err.message)")
            }
            return false
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return false
        #endif
    }

    @Callable
    func cancel() -> Bool {
        #if canImport(CoreHaptics)
        guard let player else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_PLAYER, message: "Pattern player is not initialized.")
            return false
        }
        do {
            try player.cancel()
            _lastError = nil
            return true
        } catch {
            _lastError = CHHapticError(error: error)
            return false
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return false
        #endif
    }
}

@Godot
public class CHHapticAdvancedPatternPlayer: CHHapticPatternPlayer, @unchecked Sendable {
    @Signal("error") var finished: SignalWithArguments<CHHapticError?>

    #if canImport(CoreHaptics)
    private var advancedPlayer: (any CoreHaptics.CHHapticAdvancedPatternPlayer)? {
        player as? any CoreHaptics.CHHapticAdvancedPatternPlayer
    }

    convenience init(advancedPlayer: any CoreHaptics.CHHapticAdvancedPatternPlayer) {
        self.init()
        self.player = advancedPlayer
        advancedPlayer.completionHandler = { [weak self] error in
            let wrappedError = error.map { CHHapticError(error: $0) }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.finished.emit(wrappedError)
            }
        }
    }
    #endif

    @Export var loopEnabled: Bool {
        get {
            #if canImport(CoreHaptics)
            return advancedPlayer?.loopEnabled ?? false
            #else
            return false
            #endif
        }
        set {
            #if canImport(CoreHaptics)
            advancedPlayer?.loopEnabled = newValue
            #endif
        }
    }

    @Export var loopEnd: Double {
        get {
            #if canImport(CoreHaptics)
            return advancedPlayer?.loopEnd ?? 0.0
            #else
            return 0.0
            #endif
        }
        set {
            #if canImport(CoreHaptics)
            advancedPlayer?.loopEnd = newValue
            #endif
        }
    }

    @Export var playbackRate: Float {
        get {
            #if canImport(CoreHaptics)
            return advancedPlayer?.playbackRate ?? 1.0
            #else
            return 1.0
            #endif
        }
        set {
            #if canImport(CoreHaptics)
            advancedPlayer?.playbackRate = newValue
            #endif
        }
    }

    @Callable
    func pause_at_time(time: Double = 0.0) -> Bool {
        #if canImport(CoreHaptics)
        guard let advancedPlayer else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_PLAYER, message: "Advanced pattern player is not initialized.")
            return false
        }
        do {
            try advancedPlayer.pause(atTime: time)
            _lastError = nil
            return true
        } catch {
            _lastError = CHHapticError(error: error)
            return false
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return false
        #endif
    }

    @Callable
    func resume_at_time(time: Double = 0.0) -> Bool {
        #if canImport(CoreHaptics)
        guard let advancedPlayer else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_PLAYER, message: "Advanced pattern player is not initialized.")
            return false
        }
        do {
            try advancedPlayer.resume(atTime: time)
            _lastError = nil
            return true
        } catch {
            _lastError = CHHapticError(error: error)
            return false
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return false
        #endif
    }

    @Callable
    func seek_to_offset(offsetTime: Double) -> Bool {
        #if canImport(CoreHaptics)
        guard let advancedPlayer else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_PLAYER, message: "Advanced pattern player is not initialized.")
            return false
        }
        do {
            try advancedPlayer.seek(toOffset: offsetTime)
            _lastError = nil
            return true
        } catch {
            _lastError = CHHapticError(error: error)
            return false
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return false
        #endif
    }
}

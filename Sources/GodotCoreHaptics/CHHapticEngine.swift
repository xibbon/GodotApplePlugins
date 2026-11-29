//
//  CHHapticEngine.swift
//  GodotApplePlugins
//

@preconcurrency import SwiftGodotRuntime
import Foundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif
#if canImport(AVFoundation) && !os(macOS)
import AVFoundation
#endif

@Godot
public class CHHapticEngine: RefCounted, @unchecked Sendable {
    public enum StoppedReason: Int, CaseIterable {
        case AUDIO_SESSION_INTERRUPT = 1
        case APPLICATION_SUSPENDED = 2
        case IDLE_TIMEOUT = 3
        case NOTIFY_WHEN_FINISHED = 4
        case ENGINE_DESTROYED = 5
        case GAME_CONTROLLER_DISCONNECT = 6
        case SYSTEM_ERROR = -1
    }

    public enum FinishedAction: Int, CaseIterable {
        case STOP_ENGINE = 1
        case LEAVE_ENGINE_RUNNING = 2
    }

    @Signal("reason") var stopped: SignalWithArguments<Int>
    @Signal var reset: SimpleSignal

    private var _lastError: CHHapticError?

    @Export var lastError: CHHapticError? {
        _lastError
    }

    private let stateLock = NSLock()
    private var tempAudioFiles: [Int: URL] = [:]

    private var _playsHapticsOnly: Bool = false
    private var _playsAudioOnly: Bool = false
    private var _isMutedForAudio: Bool = false
    private var _isMutedForHaptics: Bool = false
    private var _isAutoShutdownEnabled: Bool = false

    #if canImport(CoreHaptics)
    private var nativeEngine: CoreHaptics.CHHapticEngine?

    private func currentEngine() -> CoreHaptics.CHHapticEngine? {
        stateLock.lock()
        let engine = nativeEngine
        stateLock.unlock()
        return engine
    }

    private func attach(engine: CoreHaptics.CHHapticEngine, applyStoredConfig: Bool) {
        stateLock.lock()
        if applyStoredConfig {
            engine.playsHapticsOnly = _playsHapticsOnly
            engine.playsAudioOnly = _playsAudioOnly
            engine.isMutedForAudio = _isMutedForAudio
            engine.isMutedForHaptics = _isMutedForHaptics
            engine.isAutoShutdownEnabled = _isAutoShutdownEnabled
        } else {
            _playsHapticsOnly = engine.playsHapticsOnly
            _playsAudioOnly = engine.playsAudioOnly
            _isMutedForAudio = engine.isMutedForAudio
            _isMutedForHaptics = engine.isMutedForHaptics
            _isAutoShutdownEnabled = engine.isAutoShutdownEnabled
        }
        nativeEngine = engine
        stateLock.unlock()

        engine.stoppedHandler = { [weak self] reason in
            let mapped = StoppedReason.fromCoreHaptics(reason).rawValue
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.stopped.emit(mapped)
            }
        }

        engine.resetHandler = { [weak self] in
            self?.cleanupAllTempAudioFiles()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.reset.emit()
            }
        }
    }

    private func ensureEngine() -> CoreHaptics.CHHapticEngine? {
        if let existing = currentEngine() {
            return existing
        }
        do {
            let created = try CoreHaptics.CHHapticEngine()
            attach(engine: created, applyStoredConfig: true)
            _lastError = nil
            return created
        } catch {
            _lastError = CHHapticError(error: error)
            return nil
        }
    }
    #endif

    private func cleanupTempAudioFile(for resourceId: Int) {
        stateLock.lock()
        let tempURL = tempAudioFiles.removeValue(forKey: resourceId)
        stateLock.unlock()
        if let tempURL {
            try? FileManager.default.removeItem(at: tempURL)
        }
    }

    private func cleanupAllTempAudioFiles() {
        stateLock.lock()
        let urls = Array(tempAudioFiles.values)
        tempAudioFiles.removeAll()
        stateLock.unlock()
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
    }

    deinit {
        cleanupAllTempAudioFiles()
    }

    @Callable
    static func capabilities_for_hardware() -> CHHapticDeviceCapability {
        #if canImport(CoreHaptics)
        return CHHapticDeviceCapability(capability: CoreHaptics.CHHapticEngine.capabilitiesForHardware())
        #else
        return CHHapticDeviceCapability()
        #endif
    }

    @Callable
    static func time_immediate() -> Double {
        #if canImport(CoreHaptics)
        return CHHapticTimeImmediate
        #else
        return 0.0
        #endif
    }

    @Callable
    static func create() -> CHHapticEngine? {
        #if canImport(CoreHaptics)
        do {
            let native = try CoreHaptics.CHHapticEngine()
            let wrapper = CHHapticEngine()
            wrapper.attach(engine: native, applyStoredConfig: false)
            return wrapper
        } catch {
            GD.pushError("CHHapticEngine.create failed: \(error.localizedDescription)")
            return nil
        }
        #else
        GD.pushError("CoreHaptics is not available on this platform.")
        return nil
        #endif
    }

    @Callable
    static func create_with_shared_audio_session() -> CHHapticEngine? {
        #if canImport(CoreHaptics)
        do {
            #if canImport(AVFoundation) && !os(macOS)
            let native = try CoreHaptics.CHHapticEngine(audioSession: AVFoundation.AVAudioSession.sharedInstance())
            #else
            let native = try CoreHaptics.CHHapticEngine()
            #endif
            let wrapper = CHHapticEngine()
            wrapper.attach(engine: native, applyStoredConfig: false)
            return wrapper
        } catch {
            GD.pushError("CHHapticEngine.create_with_shared_audio_session failed: \(error.localizedDescription)")
            return nil
        }
        #else
        GD.pushError("CoreHaptics is not available on this platform.")
        return nil
        #endif
    }

    @Export var isReady: Bool {
        #if canImport(CoreHaptics)
        return currentEngine() != nil
        #else
        return false
        #endif
    }

    @Export var currentTime: Double {
        #if canImport(CoreHaptics)
        return currentEngine()?.currentTime ?? 0.0
        #else
        return 0.0
        #endif
    }

    @Export var playsHapticsOnly: Bool {
        get {
            #if canImport(CoreHaptics)
            if let engine = currentEngine() {
                return engine.playsHapticsOnly
            }
            #endif
            stateLock.lock()
            let val = _playsHapticsOnly
            stateLock.unlock()
            return val
        }
        set {
            stateLock.lock()
            _playsHapticsOnly = newValue
            #if canImport(CoreHaptics)
            let engine = nativeEngine
            #endif
            stateLock.unlock()
            #if canImport(CoreHaptics)
            engine?.playsHapticsOnly = newValue
            #endif
        }
    }

    @Export var playsAudioOnly: Bool {
        get {
            #if canImport(CoreHaptics)
            if let engine = currentEngine() {
                return engine.playsAudioOnly
            }
            #endif
            stateLock.lock()
            let val = _playsAudioOnly
            stateLock.unlock()
            return val
        }
        set {
            stateLock.lock()
            _playsAudioOnly = newValue
            #if canImport(CoreHaptics)
            let engine = nativeEngine
            #endif
            stateLock.unlock()
            #if canImport(CoreHaptics)
            engine?.playsAudioOnly = newValue
            #endif
        }
    }

    @Export var isMutedForAudio: Bool {
        get {
            #if canImport(CoreHaptics)
            if let engine = currentEngine() {
                return engine.isMutedForAudio
            }
            #endif
            stateLock.lock()
            let val = _isMutedForAudio
            stateLock.unlock()
            return val
        }
        set {
            stateLock.lock()
            _isMutedForAudio = newValue
            #if canImport(CoreHaptics)
            let engine = nativeEngine
            #endif
            stateLock.unlock()
            #if canImport(CoreHaptics)
            engine?.isMutedForAudio = newValue
            #endif
        }
    }

    @Export var isMutedForHaptics: Bool {
        get {
            #if canImport(CoreHaptics)
            if let engine = currentEngine() {
                return engine.isMutedForHaptics
            }
            #endif
            stateLock.lock()
            let val = _isMutedForHaptics
            stateLock.unlock()
            return val
        }
        set {
            stateLock.lock()
            _isMutedForHaptics = newValue
            #if canImport(CoreHaptics)
            let engine = nativeEngine
            #endif
            stateLock.unlock()
            #if canImport(CoreHaptics)
            engine?.isMutedForHaptics = newValue
            #endif
        }
    }

    @Export var isAutoShutdownEnabled: Bool {
        get {
            #if canImport(CoreHaptics)
            if let engine = currentEngine() {
                return engine.isAutoShutdownEnabled
            }
            #endif
            stateLock.lock()
            let val = _isAutoShutdownEnabled
            stateLock.unlock()
            return val
        }
        set {
            stateLock.lock()
            _isAutoShutdownEnabled = newValue
            #if canImport(CoreHaptics)
            let engine = nativeEngine
            #endif
            stateLock.unlock()
            #if canImport(CoreHaptics)
            engine?.isAutoShutdownEnabled = newValue
            #endif
        }
    }

    @Callable
    func start() -> Bool {
        #if canImport(CoreHaptics)
        guard let engine = ensureEngine() else {
            if _lastError == nil {
                _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "Haptic engine is not available.")
            }
            return false
        }
        do {
            try engine.start()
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
    func start_async(callback: Callable = Callable()) {
        #if canImport(CoreHaptics)
        guard let engine = ensureEngine() else {
            let err = _lastError ?? CHHapticError(code: .NOT_SUPPORTED, message: "Haptic engine is not available.")
            _lastError = err
            if callback.isValid() {
                DispatchQueue.main.async {
                    _ = callback.call(Variant(err))
                }
            }
            return
        }
        engine.start { [weak self] error in
            let wrapped = error.map { CHHapticError(error: $0) }
            DispatchQueue.main.async { [weak self] in
                self?._lastError = wrapped
                if callback.isValid() {
                    if let wrapped {
                        _ = callback.call(Variant(wrapped))
                    } else {
                        _ = callback.call(nil)
                    }
                }
            }
        }
        #else
        let err = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        _lastError = err
        if callback.isValid() {
            DispatchQueue.main.async {
                _ = callback.call(Variant(err))
            }
        }
        #endif
    }

    @Callable
    func stop(callback: Callable = Callable()) {
        #if canImport(CoreHaptics)
        guard let engine = currentEngine() else {
            _lastError = nil
            if callback.isValid() {
                DispatchQueue.main.async {
                    _ = callback.call(nil)
                }
            }
            return
        }
        engine.stop { [weak self] error in
            let wrapped = error.map { CHHapticError(error: $0) }
            DispatchQueue.main.async { [weak self] in
                self?._lastError = wrapped
                if callback.isValid() {
                    if let wrapped {
                        _ = callback.call(Variant(wrapped))
                    } else {
                        _ = callback.call(nil)
                    }
                }
            }
        }
        #else
        let err = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        _lastError = err
        if callback.isValid() {
            DispatchQueue.main.async {
                _ = callback.call(Variant(err))
            }
        }
        #endif
    }

    @Callable
    func notify_when_players_finished(
        action: Int = FinishedAction.LEAVE_ENGINE_RUNNING.rawValue,
        callback: Callable = Callable()
    ) {
        guard let parsedAction = FinishedAction(rawValue: action) else {
            let err = CHHapticError(
                code: .INVALID_ENGINE_PARAMETER,
                message: "Invalid CHHapticEngine.FinishedAction value \(action)."
            )
            _lastError = err
            GD.pushError("CHHapticEngine.notify_when_players_finished: \(err.message)")
            if callback.isValid() {
                DispatchQueue.main.async {
                    _ = callback.call(Variant(err))
                }
            }
            return
        }
        #if canImport(CoreHaptics)
        guard let engine = ensureEngine() else {
            let err = _lastError ?? CHHapticError(code: .NOT_SUPPORTED, message: "Haptic engine is not available.")
            _lastError = err
            if callback.isValid() {
                DispatchQueue.main.async {
                    _ = callback.call(Variant(err))
                }
            }
            return
        }
        let nativeAction = parsedAction.toCoreHaptics()
        engine.notifyWhenPlayersFinished { [weak self] error in
            let wrapped = error.map { CHHapticError(error: $0) }
            DispatchQueue.main.async { [weak self] in
                self?._lastError = wrapped
                if callback.isValid() {
                    if let wrapped {
                        _ = callback.call(Variant(wrapped))
                    } else {
                        _ = callback.call(nil)
                    }
                }
            }
            return nativeAction
        }
        #else
        let err = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        _lastError = err
        if callback.isValid() {
            DispatchQueue.main.async {
                _ = callback.call(Variant(err))
            }
        }
        #endif
    }

    @Callable
    func create_player(pattern: CHHapticPattern) -> CHHapticPatternPlayer? {
        #if canImport(CoreHaptics)
        guard let engine = ensureEngine() else {
            if _lastError == nil {
                _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "Haptic engine is not available.")
            }
            return nil
        }
        guard let nativePattern = pattern.pattern else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_DATA, message: "Pattern is not initialized.")
            return nil
        }
        do {
            let nativePlayer = try engine.makePlayer(with: nativePattern)
            _lastError = nil
            return CHHapticPatternPlayer(player: nativePlayer)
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
    func create_advanced_player(pattern: CHHapticPattern) -> CHHapticAdvancedPatternPlayer? {
        #if canImport(CoreHaptics)
        guard let engine = ensureEngine() else {
            if _lastError == nil {
                _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "Haptic engine is not available.")
            }
            return nil
        }
        guard let nativePattern = pattern.pattern else {
            _lastError = CHHapticError(code: .INVALID_PATTERN_DATA, message: "Pattern is not initialized.")
            return nil
        }
        do {
            let nativePlayer = try engine.makeAdvancedPlayer(with: nativePattern)
            _lastError = nil
            return CHHapticAdvancedPatternPlayer(advancedPlayer: nativePlayer)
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
    func register_audio_resource(
        pathOrUrl: String,
        useVolumeEnvelope: Bool = true,
        loopEnabled: Bool = false
    ) -> Int {
        #if canImport(CoreHaptics)
        guard let engine = ensureEngine() else {
            if _lastError == nil {
                _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "Haptic engine is not available.")
            }
            return 0
        }
        guard let url = CoreHapticsBridge.resolveFileURL(pathOrUrl) else {
            _lastError = CHHapticError(code: .FILE_NOT_FOUND, message: "Invalid audio resource path or URL.")
            return 0
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            _lastError = CHHapticError(code: .FILE_NOT_FOUND, message: "Audio resource file not found: '\(url.path)'.")
            return 0
        }
        let options: [AnyHashable: Any] = [
            CHHapticAudioResourceKeyUseVolumeEnvelope: useVolumeEnvelope,
            CHHapticAudioResourceKeyLoopEnabled: loopEnabled,
        ]
        do {
            let resourceID = try engine.registerAudioResource(url, options: options)
            _lastError = nil
            return Int(resourceID)
        } catch {
            _lastError = CHHapticError(error: error)
            return 0
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return 0
        #endif
    }

    @Callable
    func register_audio_resource_from_data(
        data: PackedByteArray,
        fileExtension: String = "wav",
        useVolumeEnvelope: Bool = true,
        loopEnabled: Bool = false
    ) -> Int {
        #if canImport(CoreHaptics)
        guard let engine = ensureEngine() else {
            if _lastError == nil {
                _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "Haptic engine is not available.")
            }
            return 0
        }
        let bytes = Array(data)
        guard !bytes.isEmpty else {
            _lastError = CHHapticError(code: .INVALID_AUDIO_RESOURCE, message: "Audio resource data is empty.")
            return 0
        }
        let sanitizedExt = fileExtension.trimmingCharacters(in: CharacterSet(charactersIn: ". \t\n"))
        let ext = sanitizedExt.isEmpty ? "wav" : sanitizedExt
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("godot-haptic-audio-\(UUID().uuidString)")
            .appendingPathExtension(ext)
        do {
            try Data(bytes).write(to: tempURL, options: .atomic)
            let options: [AnyHashable: Any] = [
                CHHapticAudioResourceKeyUseVolumeEnvelope: useVolumeEnvelope,
                CHHapticAudioResourceKeyLoopEnabled: loopEnabled,
            ]
            let resourceID = try engine.registerAudioResource(tempURL, options: options)
            let intID = Int(resourceID)
            stateLock.lock()
            tempAudioFiles[intID] = tempURL
            stateLock.unlock()
            _lastError = nil
            return intID
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            _lastError = CHHapticError(error: error)
            return 0
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return 0
        #endif
    }

    @Callable
    func unregister_audio_resource(resourceId: Int) -> Bool {
        defer {
            cleanupTempAudioFile(for: resourceId)
        }
        #if canImport(CoreHaptics)
        guard let engine = currentEngine() else {
            _lastError = CHHapticError(code: .ENGINE_NOT_RUNNING, message: "Haptic engine is not initialized.")
            return false
        }
        guard resourceId > 0 else {
            _lastError = CHHapticError(code: .INVALID_AUDIO_RESOURCE, message: "Invalid audio resource ID.")
            return false
        }
        do {
            try engine.unregisterAudioResource(CoreHaptics.CHHapticAudioResourceID(resourceId))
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
    func play_pattern_from_url(pathOrUrl: String) -> Bool {
        #if canImport(CoreHaptics)
        guard let engine = ensureEngine() else {
            if _lastError == nil {
                _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "Haptic engine is not available.")
            }
            return false
        }
        do {
            let (url, rawData) = try CoreHapticsBridge.readFileData(from: pathOrUrl)
            _ = try CoreHapticsBridge.parseAHAPJSONObject(from: rawData)
            try engine.playPattern(from: url)
            _lastError = nil
            return true
        } catch {
            _lastError = CoreHapticsBridge.wrapError(error)
            return false
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return false
        #endif
    }

    @Callable
    func play_pattern_from_data(data: PackedByteArray) -> Bool {
        #if canImport(CoreHaptics)
        guard let engine = ensureEngine() else {
            if _lastError == nil {
                _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "Haptic engine is not available.")
            }
            return false
        }
        do {
            let rawData = Data(Array(data))
            _ = try CoreHapticsBridge.parseAHAPJSONObject(from: rawData)
            try engine.playPattern(from: rawData)
            _lastError = nil
            return true
        } catch {
            _lastError = CoreHapticsBridge.wrapError(error)
            return false
        }
        #else
        _lastError = CHHapticError(code: .NOT_SUPPORTED, message: "CoreHaptics is not available on this platform.")
        return false
        #endif
    }
}

#if canImport(CoreHaptics)
extension CHHapticEngine.StoppedReason {
    static func fromCoreHaptics(_ reason: CoreHaptics.CHHapticEngine.StoppedReason) -> CHHapticEngine.StoppedReason {
        switch reason {
        case .audioSessionInterrupt: return .AUDIO_SESSION_INTERRUPT
        case .applicationSuspended: return .APPLICATION_SUSPENDED
        case .idleTimeout: return .IDLE_TIMEOUT
        case .notifyWhenFinished: return .NOTIFY_WHEN_FINISHED
        case .engineDestroyed: return .ENGINE_DESTROYED
        case .gameControllerDisconnect: return .GAME_CONTROLLER_DISCONNECT
        case .systemError: return .SYSTEM_ERROR
        @unknown default: return .SYSTEM_ERROR
        }
    }
}

extension CHHapticEngine.FinishedAction {
    func toCoreHaptics() -> CoreHaptics.CHHapticEngine.FinishedAction {
        switch self {
        case .STOP_ENGINE: return .stopEngine
        case .LEAVE_ENGINE_RUNNING: return .leaveEngineRunning
        }
    }
}
#endif

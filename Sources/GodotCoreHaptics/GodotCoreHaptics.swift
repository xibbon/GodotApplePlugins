import SwiftGodotRuntime

private func makeGodotApplePluginsCoreHapticsTypes() -> [ExtensionInitializationLevel: [Object.Type]] {
    do {
        return try [
            CHHapticError.self,
            CHHapticParameterAttributes.self,
            CHHapticDeviceCapability.self,
            CHHapticEventParameter.self,
            CHHapticDynamicParameter.self,
            CHHapticParameterCurveControlPoint.self,
            CHHapticParameterCurve.self,
            CHHapticEvent.self,
            CHHapticPattern.self,
            CHHapticPatternPlayer.self,
            CHHapticAdvancedPatternPlayer.self,
            CHHapticEngine.self,
        ].prepareForRegistration()
    } catch {
        fatalError("Failed to prepare CoreHaptics registrations: \(error)")
    }
}

private let godotApplePluginsCoreHapticsTypes = makeGodotApplePluginsCoreHapticsTypes()

public let godotApplePluginsCoreHapticsMinimumInitializationLevel = minimumInitializationLevel(
    for: godotApplePluginsCoreHapticsTypes
)

public func godotApplePluginsCoreHapticsInitialize(level: ExtensionInitializationLevel) {
    godotApplePluginsCoreHapticsTypes[level]?.forEach(register)
    if level == .editor {
#if os(macOS)
        loadEmbeddedCoreHapticsDocs()
#endif
    }
}

public func godotApplePluginsCoreHapticsDeinitialize(level: ExtensionInitializationLevel) {
    godotApplePluginsCoreHapticsTypes[level]?.reversed().forEach(unregister)
}

@_cdecl("godot_apple_plugins_core_haptics_start")
public func godotApplePluginsCoreHapticsStart(interface: OpaquePointer?, library: OpaquePointer?, extension: OpaquePointer?) -> UInt8 {
    guard let interface, let library, let `extension` else {
        print("Error: Not all parameters were initialized.")
        return 0
    }

    initializeSwiftModule(
        interface,
        library,
        `extension`,
        initHook: godotApplePluginsCoreHapticsInitialize,
        deInitHook: godotApplePluginsCoreHapticsDeinitialize,
        minimumInitializationLevel: godotApplePluginsCoreHapticsMinimumInitializationLevel
    )
    return 1
}

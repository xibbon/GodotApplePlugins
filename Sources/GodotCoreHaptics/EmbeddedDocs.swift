#if os(macOS)
import SwiftGodotRuntime

func loadEmbeddedCoreHapticsDocs() {
    _ = loadEmbeddedCoreHapticsDocsOnce
}

private let loadEmbeddedCoreHapticsDocsOnce: Void = {
    [
        PackageResources.CHHapticAdvancedPatternPlayer_xml,
        PackageResources.CHHapticDeviceCapability_xml,
        PackageResources.CHHapticDynamicParameter_xml,
        PackageResources.CHHapticEngine_xml,
        PackageResources.CHHapticError_xml,
        PackageResources.CHHapticEvent_xml,
        PackageResources.CHHapticEventParameter_xml,
        PackageResources.CHHapticParameterAttributes_xml,
        PackageResources.CHHapticParameterCurve_xml,
        PackageResources.CHHapticParameterCurveControlPoint_xml,
        PackageResources.CHHapticPattern_xml,
        PackageResources.CHHapticPatternPlayer_xml,
    ].forEach(EditorInterop.loadHelp(buffer:))
}()
#endif

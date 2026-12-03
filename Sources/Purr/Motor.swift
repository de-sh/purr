// The trackpad's haptic motor, driven through the private MultitouchSupport framework.
// Signatures follow os6/nospeaker (MIT). The public NSHapticFeedbackManager has only three
// presets, no strength control, and fires only while a finger rests on the glass, so it can't purr.
import Foundation
import IOKit

final class Motor {
    private static let mts = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
    private static func sym<T>(_ name: String) -> T? { dlsym(mts, name).map { unsafeBitCast($0, to: T.self) } }
    private static let create: (@convention(c) (UInt64) -> Unmanaged<CFTypeRef>?)? = sym("MTActuatorCreateFromDeviceID")
    private static let open: (@convention(c) (CFTypeRef) -> Int32)? = sym("MTActuatorOpen")
    private static let close: (@convention(c) (CFTypeRef) -> Int32)? = sym("MTActuatorClose")
    private static let actuationCreate: (@convention(c) (CFDictionary, Int32) -> UnsafeMutableRawPointer?)? = sym("MTActuationCreateFromDictionary")
    private static let actuationPlay: (@convention(c) (UnsafeMutableRawPointer, UnsafeMutableRawPointer, UInt32, Float, Float) -> Int32)? = sym("MTActuationActuate")

    private var ref: CFTypeRef

    /// Opens the first multitouch device with a haptic actuator: the built-in trackpad or a Magic Trackpad.
    init?() {
        guard Self.actuationCreate != nil, Self.actuationPlay != nil, let ref = Self.openActuator() else { return nil }
        self.ref = ref
    }

    deinit { _ = Self.close?(ref) }

    /// Plays one waveform at `level` (0-1). Returns false if the driver rejected it.
    @discardableResult
    func play(_ shape: CFDictionary, level: Float) -> Bool {
        guard let act = Self.actuationCreate?(shape, 0) else { return false }
        defer { Unmanaged<AnyObject>.fromOpaque(act).release() }
        let motor = Unmanaged.passUnretained(ref as AnyObject).toOpaque()
        if Self.actuationPlay?(act, motor, 0, min(1, max(0, level)), 0) != 0 {
            // The handle goes stale across sleep/wake: reopen it for the next call.
            _ = Self.close?(ref)
            if let fresh = Self.openActuator() { ref = fresh }
            return false
        }
        return true
    }

    private static func openActuator() -> CFTypeRef? {
        guard let id = trackpadID(), let ref = create?(id)?.takeRetainedValue(), open?(ref) == 0 else { return nil }
        return ref
    }

    private static func trackpadID() -> UInt64? {
        var it: io_iterator_t = 0
        IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleMultitouchDevice"), &it)
        defer { IOObjectRelease(it) }
        while case let dev = IOIteratorNext(it), dev != 0 {
            defer { IOObjectRelease(dev) }
            func prop(_ k: String) -> Any? { IORegistryEntryCreateCFProperty(dev, k as CFString, nil, 0)?.takeRetainedValue() }
            if prop("ActuationSupported") as? Bool == true, let id = prop("Multitouch ID") as? NSNumber { return id.uint64Value }
        }
        return nil
    }
}

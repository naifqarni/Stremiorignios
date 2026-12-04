// The formatting is rough and I'm not going to bother. Pull requests that fix it are welcome; complaints without one help neither me nor the end user.
// The iPhone Duo's own API (iOS 27.1) for the app's C layer: UIView's reserved regions (the fold, a "division", and the
// cameras, "occlusions") are declared in UIKit's Swift overlay only, so they are read here and handed on as plain C
// functions (@_cdecl), as fold_ios.m asks for them. Built by tools/ios/build.sh with swiftc, against the same SDK; the
// Swift runtime is the system's own (iOS 12.2 on). Every call answers "nothing" before iOS 27.1, on any other iPhone.
import UIKit

private var hingeIx: AnyObject?
private var hStatus: Int32 = -1 // -1 no hinge, 0 closed, 1 partly open, 2 fully open
private var hDeg: Float = 180
private var hGen: UInt32 = 0
private var hCallback: (@convention(c) () -> Void)?

private func view(_ p: UnsafeMutableRawPointer?) -> UIView? {
    guard let p = p else { return nil }
    return Unmanaged<UIView>.fromOpaque(p).takeUnretainedValue()
}

/// 1 when this system has the iPhone Duo's API (iOS 27.1 or later)
@_cdecl("sb_duo_api")
public func sb_duo_api() -> Int32 {
    if #available(iOS 27.1, *) { return 1 }
    return 0
}

/// The hinge, watched from this view (the app's window): each change calls `changed` (on the main thread).
/// Only a trigger to read the regions again, and the posture for the log; never a layout decision of its own.
@_cdecl("sb_duo_hinge_start")
public func sb_duo_hinge_start(_ p: UnsafeMutableRawPointer?, _ changed: (@convention(c) () -> Void)?) -> Int32 {
    guard let v = view(p) else { return 0 }
    hCallback = changed
    if #available(iOS 27.1, *) {
        let ix = UIHingeInteraction { _, update in
            var st: Int32 = -1
            var deg: Float = 180
            if let h = update.hinge {
                switch h.status {
                case .closed: st = 0
                case .partiallyOpen: st = 1
                case .fullyOpen: st = 2
                default: st = -1
                }
                deg = Float(h.angle) * 180 / Float.pi
            }
            hStatus = st
            hDeg = deg
            hGen &+= 1
            hCallback?()
        }
        v.addInteraction(ix)
        hingeIx = ix
        return 1
    }
    return 0
}

/// The hinge now: -1 no hinge (or not known yet), 0 closed, 1 partly open, 2 fully open; its angle in degrees
@_cdecl("sb_duo_hinge")
public func sb_duo_hinge(_ deg: UnsafeMutablePointer<Float>?) -> Int32 {
    deg?.pointee = hDeg
    return hStatus
}

/// The reserved regions across this view, in its own points, inactive ones too (a fold lying flat is inactive and
/// 0 wide): six floats each, kind (1 division, 2 occlusion), active (1/0), x, y, width, height. Returns how many.
@_cdecl("sb_duo_regions")
public func sb_duo_regions(_ p: UnsafeMutableRawPointer?, _ out: UnsafeMutablePointer<Float>?, _ max: Int32) -> Int32 {
    guard let v = view(p), let out = out, max > 0 else { return 0 }
    var n: Int32 = 0
    if #available(iOS 27.1, *) {
        func put(_ kind: Float, _ active: Bool, _ f: CGRect) {
            if n >= max { return }
            let o = out + Int(n) * 6
            o[0] = kind; o[1] = active ? 1 : 0
            o[2] = Float(f.origin.x); o[3] = Float(f.origin.y); o[4] = Float(f.size.width); o[5] = Float(f.size.height)
            n += 1
        }
        for r in v.reservedRegions(kind: .division, options: .includeInactive) { put(1, r.isActive, r.frame) }
        for r in v.reservedRegions(kind: .occlusion, options: .includeInactive) { put(2, r.isActive, r.frame) }
    }
    return n
}

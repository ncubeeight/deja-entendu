// Drives the running app through the accessibility API for screenshots.
//   uidriver info                          displays, modes and permissions
//   uidriver <pid> dump                    accessibility tree
//   uidriver <pid> size <w> <h> <x> <y>    place and size the main window
//   uidriver <pid> window                  main window's CGWindowID
//   uidriver <pid> scroll <points>       scroll the main window down (negative: up)
//   uidriver <pid> keys <code>...          press keys by virtual key code
//   uidriver <pid> click <text> [n]        click the nth element matching text
import AppKit
import ApplicationServices

func attr(_ e: AXUIElement, _ name: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}
func label(_ e: AXUIElement) -> String {
    ["AXTitle", "AXDescription", "AXValue"].compactMap { attr(e, $0) as? String }.filter { !$0.isEmpty }.joined(separator: " | ")
}
func frame(_ e: AXUIElement) -> CGRect {
    var p = CGPoint.zero, s = CGSize.zero
    if let v = attr(e, "AXPosition") { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
    if let v = attr(e, "AXSize") { AXValueGetValue(v as! AXValue, .cgSize, &s) }
    return CGRect(origin: p, size: s)
}
func walk(_ e: AXUIElement, _ depth: Int = 0, _ visit: (AXUIElement, Int) -> Void) {
    visit(e, depth)
    guard depth < 40 else { return }
    for c in (attr(e, "AXChildren") as? [AXUIElement]) ?? [] { walk(c, depth + 1, visit) }
}
let args = CommandLine.arguments
if args[1] == "info" {
    print("AX trusted:", AXIsProcessTrusted(), " screen capture:", CGPreflightScreenCaptureAccess())
    let id = CGMainDisplayID()
    let opts = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
    for m in (CGDisplayCopyAllDisplayModes(id, opts) as? [CGDisplayMode]) ?? [] {
        print("mode \(m.width)x\(m.height) pixels \(m.pixelWidth)x\(m.pixelHeight)")
    }
    exit(0)
}
let pid = pid_t(args[1])!
let app = AXUIElementCreateApplication(pid)
switch args[2] {
case "dump":
    walk(app) { e, d in
        print(String(repeating: "  ", count: d), attr(e, "AXRole") as? String ?? "?", label(e).prefix(80), frame(e))
    }
case "size":
    guard let w = (attr(app, "AXWindows") as? [AXUIElement])?.first else { print("no window"); exit(1) }
    var s = CGSize(width: Double(args[3])!, height: Double(args[4])!), p = CGPoint(x: Double(args[5])!, y: Double(args[6])!)
    AXUIElementSetAttributeValue(w, "AXPosition" as CFString, AXValueCreate(.cgPoint, &p)!)
    AXUIElementSetAttributeValue(w, "AXSize" as CFString, AXValueCreate(.cgSize, &s)!)
    usleep(500_000)
    print(frame(w))
case "window":
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    let mine = list.filter { $0[kCGWindowOwnerPID as String] as? Int32 == pid && $0[kCGWindowLayer as String] as? Int == 0 }
    func area(_ w: [String: Any]) -> Double {
        let b = w[kCGWindowBounds as String] as? [String: Double] ?? [:]
        return (b["Width"] ?? 0) * (b["Height"] ?? 0)
    }
    guard let big = mine.max(by: { area($0) < area($1) }) else { exit(1) }
    print(big[kCGWindowNumber as String] as! Int)
case "click":
    var hits: [AXUIElement] = []
    walk(app) { e, _ in if label(e).contains(args[3]), frame(e).width > 0 { hits.append(e) } }
    let n = args.count > 4 ? Int(args[4]) ?? 0 : 0
    guard n < hits.count else { print("not found:", args[3]); exit(1) }
    let f = frame(hits[n])
    // "right" as the last argument clicks near the trailing edge, where a Form row shows its value.
    let c = CGPoint(x: args.last == "right" ? f.maxX - 30 : f.midX, y: f.midY)
    for t in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: c, mouseButton: .left)?.post(tap: .cghidEventTap)
        usleep(80_000)
    }
    print("clicked", label(hits[n]), f)
case "keys":
    for k in args[3...] {
        for down in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(k)!, keyDown: down)?.post(tap: .cghidEventTap); usleep(80_000) }
    }
case "scroll":
    guard let w = (attr(app, "AXWindows") as? [AXUIElement])?.first else { exit(1) }
    let f = frame(w), c = CGPoint(x: f.midX, y: f.midY)
    CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: c, mouseButton: .left)?.post(tap: .cghidEventTap)
    let points = Int(args[3])!
    for _ in 0..<(abs(points) / 20) {
        let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: points > 0 ? -20 : 20, wheel2: 0, wheel3: 0)
        e?.location = c
        e?.post(tap: .cghidEventTap)
        usleep(15_000)
    }
default: exit(2)
}

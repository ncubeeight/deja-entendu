import SwiftUI
import UIKit
let big = UITraitCollection(preferredContentSizeCategory: .accessibilityMedium)
print("PROBE idiom", UIDevice.current.userInterfaceIdiom.rawValue)
for (n, s) in [("body", UIFont.TextStyle.body), ("caption", .caption1), ("headline", .headline)] {
    print("PROBE uifont", n, UIFont.preferredFont(forTextStyle: s).pointSize,
          UIFont.preferredFont(forTextStyle: s, compatibleWith: big).pointSize,
          "metrics", UIFontMetrics(forTextStyle: s).scaledValue(for: 17, compatibleWith: big))
}
@MainActor func size<V: View>(_ name: String, _ v: V, _ tweak: (UIViewController) -> Void = { _ in }) {
    let h = UIHostingController(rootView: v); tweak(h)
    print("PROBE", name, h.sizeThatFits(in: CGSize(width: 2000, height: 2000)))
}
struct Scaled: View { @ScaledMetric(relativeTo: .body) var m: CGFloat = 17; var body: some View { Color.red.frame(width: m, height: m) } }
MainActor.assumeIsolated {
    let t = Text("Hello Déjà Entendu")
    size("plain", t)
    size("dynamicTypeSize", t.dynamicTypeSize(.accessibility1))
    size("dynamicTypeSize caption", t.font(.caption).dynamicTypeSize(.accessibility1))
    size("caption", t.font(.caption))
    size("traitOverride", t) { $0.traitOverrides.preferredContentSizeCategory = .accessibilityMedium }
    size("env font 28", t.environment(\.font, .system(size: 28)))
    size("scaledBy 1.5 body", t.font(.body.scaled(by: 1.5)))
    size("scaledBy 1.5 caption", t.font(.caption.weight(.semibold).scaled(by: 1.5)))
    size("ScaledMetric", Scaled().dynamicTypeSize(.accessibility1))
}

import SwiftUI
import WidgetKit

// Self-contained (no BitChordCompat import): this target is the widget extension, which may not
// link the kit's compat module, so this one shim lives beside the widget bundle that uses it.
//
// `WidgetConfiguration` is a SwiftUI protocol (it moved out of WidgetKit in recent SDKs), so
// SwiftUI must be imported for the type to be in scope; WidgetKit supplies
// `@WidgetConfigurationBuilder` and `contentMarginsDisabled()`.

public extension WidgetConfiguration {
    /// `contentMarginsDisabled()` (iOS 17, WWDC23's widget content margins): before that, a widget
    /// has no default margin to disable, so this is a no-op.
    @WidgetConfigurationBuilder
    func compatContentMarginsDisabled() -> some WidgetConfiguration {
        if #available(iOS 17.0, *) {
            contentMarginsDisabled()
        } else {
            self
        }
    }
}

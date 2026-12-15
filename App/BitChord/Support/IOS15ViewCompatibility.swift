import SwiftUI

/// A GeometryReader/PreferenceKey equivalent for the newer onGeometryChange modifier.
private struct GeometryChangePreferenceKey<Value: Equatable>: PreferenceKey {
    static var defaultValue: Value? { nil }

    static func reduce(value: inout Value?, nextValue: () -> Value?) {
        if let next = nextValue() {
            value = next
        }
    }
}

extension View {
    func onGeometryChangeCompat<Value: Equatable>(
        for valueType: Value.Type,
        of transform: @escaping (GeometryProxy) -> Value,
        action: @escaping (Value) -> Void
    ) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: GeometryChangePreferenceKey<Value>.self,
                    value: transform(proxy)
                )
            }
        )
        .onPreferenceChange(GeometryChangePreferenceKey<Value>.self) { value in
            if let value { action(value) }
        }
    }

    func onGeometryChangeCompat<Value: Equatable>(
        for valueType: Value.Type,
        _ transform: @escaping (GeometryProxy) -> Value,
        action: @escaping (Value) -> Void
    ) -> some View {
        onGeometryChangeCompat(for: valueType, of: transform, action: action)
    }
}

extension View {
    /// Replaces the iOS 17 selection sensory-feedback modifier with the app's UIKit haptics.
    func selectionFeedbackCompat<Value: Equatable>(trigger: Value) -> some View {
        onChange(of: trigger) { _ in
            Haptics.shared.play(.select)
        }
    }
}

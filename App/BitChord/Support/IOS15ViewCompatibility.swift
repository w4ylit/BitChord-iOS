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

extension View {
    /// Applies sheet detents where the system supports them; iOS 15 keeps its native sheet size.
    @ViewBuilder
    func compatibleSheetDetents(_ detents: [String]) -> some View {
        if #available(iOS 16.0, *) {
            let values = Set(detents.map {
                $0 == "medium" ? PresentationDetent.medium : PresentationDetent.large
            })
            self.presentationDetents(values)
        } else {
            self
        }
    }
}

extension View {
    /// Applies a fixed-height sheet detent on iOS 16+, leaving iOS 15's native sheet presentation.
    @ViewBuilder
    func compatibleSheetHeight(_ height: CGFloat) -> some View {
        if #available(iOS 16.0, *) {
            self.presentationDetents([.height(height)])
        } else {
            self
        }
    }
}

private struct OnChangeCompatModifier<Value: Equatable>: ViewModifier {
    let value: Value
    let initial: Bool
    let action: (Value, Value) -> Void

    @State private var previousValue: Value?
    @State private var hasAppeared = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard !hasAppeared else { return }
                hasAppeared = true
                previousValue = value
                if initial { action(value, value) }
            }
            .onChange(of: value) { newValue in
                let oldValue = previousValue ?? newValue
                previousValue = newValue
                action(oldValue, newValue)
            }
    }
}

extension View {
    /// Backports the old/new value callback and optional initial delivery to iOS 15.
    func onChangeCompat<Value: Equatable>(
        of value: Value,
        initial: Bool = false,
        perform action: @escaping (Value, Value) -> Void
    ) -> some View {
        modifier(OnChangeCompatModifier(value: value, initial: initial, action: action))
    }
}

extension View {
    /// Hides the native back button on systems that expose the SwiftUI modifier.
    /// iOS 15 keeps its native back affordance; the screen's custom back action remains available.
    @ViewBuilder
    func compatibleNavigationBarBackButtonHidden(_ hidden: Bool) -> some View {
        if #available(iOS 16.0, *) {
            self.navigationBarBackButtonHidden(hidden)
        } else {
            self
        }
    }
}

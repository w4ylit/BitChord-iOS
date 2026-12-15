import SwiftUI
import UIKit

/// A small iOS 15-compatible replacement for SwiftUI's iOS 16 ShareLink.
struct ActivityShareButton<Label: View>: View {
    private let items: [Any]
    private let label: Label
    @State private var isPresented = false

    init(items: [Any], @ViewBuilder label: () -> Label) {
        self.items = items
        self.label = label()
    }

    var body: some View {
        Button {
            isPresented = true
        } label: {
            label
        }
        .sheet(isPresented: $isPresented) {
            ActivityShareController(items: items)
        }
    }
}

private struct ActivityShareController: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

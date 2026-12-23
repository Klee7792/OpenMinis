//
//  VerticalBarProbe.swift
//  Minis
//
//  [UI-261025-03] Whether the system puts this window's bars in its vertical
//  bar (iPhone Duo), for SwiftUI views.
//
//  `UITraitCollection.verticalBarEdge` is iOS 27 and not in the iOS 26 SDK
//  this app is built with, so the probe always reports false (horizontal bar).
//

import SwiftUI
import UIKit

struct VerticalBarProbe: UIViewRepresentable {
    @Binding var usesVerticalBar: Bool

    final class ProbeView: UIView {
        var onChange: ((Bool) -> Void)?
        private var last: Bool?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isHidden = true
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { report() }
        }

        func report() {
            let vertical = false
            guard vertical != last else { return }
            last = vertical
            let onChange = onChange
            DispatchQueue.main.async { onChange?(vertical) }
        }
    }

    /// [FIX-261027-01] The same answer read from the foreground scene's key
    /// window right now. Always false without the vertical-bar trait.
    @MainActor
    static func sceneUsesVerticalBar() -> Bool {
        false
    }

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView(frame: .zero)
        let binding = $usesVerticalBar
        view.onChange = { value in
            if binding.wrappedValue != value { binding.wrappedValue = value }
        }
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {}

    @available(iOS 16.0, *)
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: ProbeView, context: Context) -> CGSize? {
        .zero
    }
}

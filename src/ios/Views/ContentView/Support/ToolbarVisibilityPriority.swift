//  ToolbarVisibilityPriority.swift
//  Minis
//
//  [UI-261024-01] Toolbar item priorities, applied where the OS has them.
//

import SwiftUI

/// [UI-261024-01] Which toolbar items stay visible when the bar runs out of
/// room. The iOS 27 `visibilityPriority` API is not in the iOS 26 SDK this app
/// is built with, so this is a no-op: earlier systems keep their usual
/// behaviour.
enum MinisToolbarPriority {
    case low, standard, high
    /// Above every other item: the last to leave the bar.
    case highest
}

extension ToolbarContent {
    /// See `MinisToolbarPriority`.
    @ToolbarContentBuilder
    func minisVisibilityPriority(_ priority: MinisToolbarPriority) -> some ToolbarContent {
        self
    }
}

//
//  Open.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import Foundation
import SwiftUI

extension AllDecksActions {
    /// Open the tapped node. For folders this typically means selecting it; for sets, show details.
    /// - Parameters:
    ///   - node: The node to open.
    ///   - selection: A binding to the current column selection so we can update it.
    static func open(_ node: Node, selection: Binding<Node?>) {
        // For now, just select the node in-place. Real navigation can be implemented later.
        selection.wrappedValue = node
    }
}


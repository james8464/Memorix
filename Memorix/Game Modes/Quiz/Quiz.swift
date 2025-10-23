//
//  Quiz.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
import Foundation

// MARK: - Main Quiz Entry Point

/// Main function to start a quiz session
func startQuiz(
    session: QuizSession,
    onBack: (() -> Void)? = nil,
    onDone: @escaping () -> Void
) -> some View {
    QuizView(session: session, onBack: onBack, onDone: onDone)
}
import Foundation
import SwiftUI
import SQLite


// quiz entry point
func startQuiz(session: QuizSession, onBack: (() -> Void)? = nil, onDone: @escaping () -> Void) -> some SwiftUI.View
{
    QuizView(session: session, onBack: onBack, onDone: onDone)
}

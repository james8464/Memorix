import Foundation
import SwiftUI
import SQLite


// quiz entry point
func startQuiz(session: QuizSession, onBack: (() -> Void)? = nil, onDone: @escaping () -> Void) -> some SwiftUI.View //OBJECTIVE GM-2.1
{
    QuizView(session: session, onBack: onBack, onDone: onDone)
}

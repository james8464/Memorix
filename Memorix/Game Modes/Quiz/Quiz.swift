// humanised

import SwiftUI
import Foundation

func startQuiz(
    session: QuizSession,
    onBack: (() -> Void)? = nil,
    onDone: @escaping () -> Void
) -> some View
{
    QuizView(session: session, onBack: onBack, onDone: onDone)
}
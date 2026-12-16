import UIKit

extension UIScrollView {
    /// Makes a scroll view draw nothing of its own. On iOS 26 and later every scroll view gets "scroll
    /// edge effects": a soft blur or fade, the width of a bar, along an edge where content slides under
    /// a bar. It is drawn above the scroll view's own content and nothing else, so on the More page it
    /// covered the top row of keys (they live in a scroll view) but not Speak word (a sibling view).
    /// Our pages draw their own keys and have no system bars, so every edge effect is switched off, and
    /// the system never adds insets for safe areas.
    func removeSystemScrollChrome() {
        contentInsetAdjustmentBehavior = .never
        if #available(iOS 26.0, *) {
            topEdgeEffect.isHidden = true
            bottomEdgeEffect.isHidden = true
            leftEdgeEffect.isHidden = true
            rightEdgeEffect.isHidden = true
        }
    }
}

import SwiftUI

/// One shared easing curve and duration scale for the app's state/feedback
/// transitions (stage switches, stepper progress, hover, result messages).
/// No hero/entrance choreography — see DESIGN.md's Flat-Chrome Rule and
/// PRODUCT.md's "confidence through restraint": motion here conveys state,
/// it doesn't decorate.
enum Motion {
    /// Ease-out-quart (`cubic-bezier(0.25, 1, 0.5, 1)`): confident,
    /// decisive deceleration, no bounce/elastic. Collapses to a near-instant
    /// linear step when Reduce Motion is on.
    static func easeOut(_ duration: Double, reduced: Bool) -> Animation {
        reduced ? .linear(duration: 0.01) : .timingCurve(0.25, 1, 0.5, 1, duration: duration)
    }
}

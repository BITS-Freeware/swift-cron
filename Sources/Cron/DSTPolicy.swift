import Foundation

/// How a schedule behaves when a wall-clock time falls on a daylight-saving
/// transition. See `docs/decisions/0004` and `docs/DST.md`.
public enum DSTPolicy: Equatable {
    /// cronie's rules (the default): a time skipped by a spring-forward runs
    /// once at the first valid minute after the gap (the gap end); a repeated
    /// (fall-back) hour runs once, in its first occurrence.
    case cronie
    /// The other common behavior: a skipped time runs at the wall time shifted
    /// by the transition amount (what Foundation does by default); a repeated
    /// hour still runs once, in its first occurrence.
    case shiftByTransition
}

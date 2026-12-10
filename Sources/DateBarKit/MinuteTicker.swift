import Foundation

/// Calls back on a steady beat, so the world clock's times stay current.
@MainActor
public protocol Ticking: AnyObject {
    func start(_ tick: @escaping @MainActor () -> Void)
}

/// Ticks at the start of every minute (or every `period`), lined up with the clock, so a time
/// on screen changes when the minute does rather than up to a minute late.
@MainActor
public final class MinuteTicker: Ticking {
    public nonisolated static let minute: TimeInterval = 60

    private let clock: Clock
    private let period: TimeInterval
    private(set) var timer: Timer?

    public init(clock: Clock, period: TimeInterval = MinuteTicker.minute) {
        self.clock = clock
        self.period = period
    }

    public func start(_ tick: @escaping @MainActor () -> Void) {
        let now = clock.now().timeIntervalSinceReferenceDate
        let next = Date(timeIntervalSinceReferenceDate: (floor(now / period) + 1) * period)
        let timer = Timer(fire: next, interval: period, repeats: true) { _ in
            MainActor.assumeIsolated { tick() }
        }
        // Common modes, so it keeps ticking while the popover is tracking the mouse.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}

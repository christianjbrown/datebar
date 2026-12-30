import os

/// Keeps the real reason for a failure, which the user is never shown.
public protocol ErrorLogging {
    func log(_ error: Error)
}

/// Writes to the unified log.
public struct SystemErrorLog: ErrorLogging {
    private static let subsystem = "DateBar"
    private static let category = "errors"
    private let logger = Logger(subsystem: subsystem, category: category)

    public init() {}

    public func log(_ error: Error) {
        logger.error("\(String(describing: error), privacy: .public)")
    }
}

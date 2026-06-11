import Foundation
import OSLog

enum PerformanceLog {
    static let subsystem = "com.sunshine.wintab"

    static func elapsedMilliseconds(since start: CFAbsoluteTime) -> Double {
        (CFAbsoluteTimeGetCurrent() - start) * 1000
    }

    static func logIfSlow(
        _ logger: Logger,
        operation: String,
        start: CFAbsoluteTime,
        thresholdMs: Double,
        details: @autoclosure () -> String = ""
    ) {
        let elapsedMs = elapsedMilliseconds(since: start)
        guard elapsedMs >= thresholdMs else { return }
        let suffix = details()
        if suffix.isEmpty {
            logger.warning("slow operation=\(operation, privacy: .public) latencyMs=\(elapsedMs, privacy: .public)")
        } else {
            logger.warning("slow operation=\(operation, privacy: .public) latencyMs=\(elapsedMs, privacy: .public) \(suffix, privacy: .public)")
        }
    }

    static func logDebug(
        _ logger: Logger,
        enabled: Bool,
        _ message: String
    ) {
        guard enabled else { return }
        logger.info("\(message, privacy: .public)")
    }
}

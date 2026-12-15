import Foundation

/// Sleeps for a Swift Duration using the iOS 15-compatible nanoseconds overload.
func sleep(for duration: Duration) async throws {
    let components = duration.components
    let seconds = UInt64(max(0, components.seconds))
    let fractionalNanoseconds = UInt64(max(0, components.attoseconds / 1_000_000_000))
    let wholeNanoseconds = seconds.multipliedReportingOverflow(by: 1_000_000_000)
    let totalNanoseconds = wholeNanoseconds.partialValue.addingReportingOverflow(fractionalNanoseconds)
    let nanoseconds = wholeNanoseconds.overflow || totalNanoseconds.overflow
        ? UInt64.max
        : totalNanoseconds.partialValue
    try await Task.sleep(nanoseconds: nanoseconds)
}

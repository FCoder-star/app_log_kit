import Foundation
import MetricKit
import UIKit

private func appLogKitUncaughtExceptionHandler(_ exception: NSException) {
  AppLogIosCollector.shared.handleUncaughtException(exception)
}

final class AppLogIosCollector {
  static let shared = AppLogIosCollector()

  private let maxFiles = 200
  private let writeLock = NSLock()

  private var exceptionHandlerInstalled = false
  private var previousExceptionHandler: NSUncaughtExceptionHandler?
  private var metricKitSubscriber: AnyObject?
  private var metricKitInstalled = false

  private init() {}

  func install(
    collectUncaughtExceptions: Bool,
    collectMetricKitDiagnostics: Bool
  ) {
    if collectUncaughtExceptions {
      installUncaughtExceptionHandler()
    }

    if collectMetricKitDiagnostics {
      if #available(iOS 14.0, *) {
        installMetricKitDiagnostics()
      }
    }
  }

  private func installUncaughtExceptionHandler() {
    guard !exceptionHandlerInstalled else { return }

    previousExceptionHandler = NSGetUncaughtExceptionHandler()
    NSSetUncaughtExceptionHandler(appLogKitUncaughtExceptionHandler)
    exceptionHandlerInstalled = true
  }

  @available(iOS 14.0, *)
  private func installMetricKitDiagnostics() {
    guard !metricKitInstalled else { return }

    let subscriber = AppLogMetricKitSubscriber()
    metricKitSubscriber = subscriber
    metricKitInstalled = true
    MXMetricManager.shared.add(subscriber)
    subscriber.recordPastDiagnosticPayloads()
  }

  fileprivate func handleUncaughtException(_ exception: NSException) {
    let now = Date()
    let exceptionName = exception.name.rawValue
    let reason = exception.reason ?? ""
    let id = "ios_exception_\(millisecondsSince1970(now))_\(UUID().uuidString)"
    let stackTrace = exception.callStackSymbols.joined(separator: "\n")

    let record: [String: Any] = [
      "id": id,
      "level": "fatal",
      "message": "NSException",
      "timestamp": isoTimestamp(now),
      "tag": "ios_exception",
      "error": "\(exceptionName): \(reason)",
      "stackTrace": stackTrace,
      "extra": [
        "type": "ios_uncaught_exception",
        "exceptionName": exceptionName,
        "reason": reason,
        "thread": Thread.isMainThread ? "main" : "background",
        "threadName": Thread.current.name ?? "",
        "callStackReturnAddresses": exception.callStackReturnAddresses.map {
          $0.stringValue
        },
        "previousHandlerInstalled": previousExceptionHandler != nil
      ],
      "app": appInfo(),
      "device": deviceInfo()
    ]

    writeRecord(record, id: id)
    previousExceptionHandler?(exception)
  }

  @available(iOS 14.0, *)
  fileprivate func writeDiagnosticPayload(_ payload: MXDiagnosticPayload) {
    let payloadData = payload.jsonRepresentation()
    let payloadObject = try? JSONSerialization.jsonObject(with: payloadData)
    let payloadText = String(data: payloadData, encoding: .utf8) ?? ""
    let id = metricPayloadId(payload, data: payloadData)
    let now = Date()

    var diagnosticCounts: [String: Any] = [
      "crashDiagnostics": payload.crashDiagnostics?.count ?? 0,
      "cpuExceptionDiagnostics": payload.cpuExceptionDiagnostics?.count ?? 0,
      "diskWriteExceptionDiagnostics":
        payload.diskWriteExceptionDiagnostics?.count ?? 0,
      "hangDiagnostics": payload.hangDiagnostics?.count ?? 0
    ]
    if #available(iOS 16.0, *) {
      diagnosticCounts["appLaunchDiagnostics"] =
        payload.appLaunchDiagnostics?.count ?? 0
    }

    let record: [String: Any] = [
      "id": id,
      "level": "fatal",
      "message": "MetricKit diagnostic payload",
      "timestamp": isoTimestamp(now),
      "tag": "ios_metric_diagnostic",
      "error": "ios_metric_diagnostic",
      "stackTrace": "",
      "extra": [
        "type": "ios_metric_diagnostic",
        "timeStampBegin": isoTimestamp(payload.timeStampBegin),
        "timeStampEnd": isoTimestamp(payload.timeStampEnd),
        "diagnosticCounts": diagnosticCounts,
        "metricKitPayload": payloadObject ?? payloadText
      ],
      "app": appInfo(),
      "device": deviceInfo()
    ]

    writeRecord(record, id: id)
  }

  @available(iOS 14.0, *)
  private func metricPayloadId(
    _ payload: MXDiagnosticPayload,
    data: Data
  ) -> String {
    let begin = millisecondsSince1970(payload.timeStampBegin)
    let end = millisecondsSince1970(payload.timeStampEnd)
    return "ios_metric_\(begin)_\(end)_\(stableHashHex(data))"
  }

  private func writeRecord(_ record: [String: Any], id: String) {
    writeLock.lock()
    defer { writeLock.unlock() }

    do {
      let directory = try logDirectory()
      let fileUrl = directory.appendingPathComponent("\(id).json")
      if FileManager.default.fileExists(atPath: fileUrl.path) {
        return
      }

      let data = try JSONSerialization.data(
        withJSONObject: record,
        options: [.prettyPrinted]
      )
      try data.write(to: fileUrl, options: [.atomic])
      enforceRetention(in: directory)
    } catch {
      // Native logging must never replace the host application's original
      // failure or make startup fail.
    }
  }

  private func logDirectory() throws -> URL {
    let root = FileManager.default.urls(
      for: .documentDirectory,
      in: .userDomainMask
    ).first ?? URL(fileURLWithPath: NSTemporaryDirectory())
    let directory = root.appendingPathComponent("app_logs", isDirectory: true)
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
    return directory
  }

  private func enforceRetention(in directory: URL) {
    guard
      let files = try? FileManager.default.contentsOfDirectory(
        at: directory,
        includingPropertiesForKeys: [.contentModificationDateKey],
        options: [.skipsHiddenFiles]
      )
    else {
      return
    }

    let jsonFiles = files.filter { $0.pathExtension == "json" }
    guard jsonFiles.count > maxFiles else { return }

    let sorted = jsonFiles.sorted { left, right in
      modificationDate(left) > modificationDate(right)
    }

    for file in sorted.dropFirst(maxFiles) {
      try? FileManager.default.removeItem(at: file)
    }
  }

  private func modificationDate(_ url: URL) -> Date {
    let values = try? url.resourceValues(forKeys: [.contentModificationDateKey])
    return values?.contentModificationDate ?? .distantPast
  }

  private func appInfo() -> [String: Any] {
    let bundle = Bundle.main
    return [
      "appName": bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
        ?? "",
      "packageName": bundle.bundleIdentifier ?? "",
      "versionName": bundle.object(
        forInfoDictionaryKey: "CFBundleShortVersionString"
      ) as? String ?? "",
      "versionCode": bundle.object(forInfoDictionaryKey: "CFBundleVersion")
        as? String ?? ""
    ]
  }

  private func deviceInfo() -> [String: Any] {
    let device = UIDevice.current
    return [
      "platform": "ios",
      "name": device.name,
      "model": device.model,
      "systemName": device.systemName,
      "systemVersion": device.systemVersion,
      "machine": machineName()
    ]
  }

  private func machineName() -> String {
    var systemInfo = utsname()
    uname(&systemInfo)
    return withUnsafePointer(to: &systemInfo.machine) {
      $0.withMemoryRebound(to: CChar.self, capacity: 1) {
        String(validatingUTF8: $0) ?? ""
      }
    }
  }

  fileprivate func isoTimestamp(_ date: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.string(from: date)
  }

  private func millisecondsSince1970(_ date: Date) -> Int64 {
    Int64((date.timeIntervalSince1970 * 1000).rounded())
  }

  private func stableHashHex(_ data: Data) -> String {
    var hash: UInt64 = 0xcbf29ce484222325
    for byte in data {
      hash ^= UInt64(byte)
      hash &*= 0x100000001b3
    }
    return String(format: "%016llx", hash)
  }
}

@available(iOS 14.0, *)
private final class AppLogMetricKitSubscriber: NSObject,
  MXMetricManagerSubscriber {
  func didReceive(_ payloads: [MXDiagnosticPayload]) {
    payloads.forEach { payload in
      AppLogIosCollector.shared.writeDiagnosticPayload(payload)
    }
  }

  func recordPastDiagnosticPayloads() {
    MXMetricManager.shared.pastDiagnosticPayloads.forEach { payload in
      AppLogIosCollector.shared.writeDiagnosticPayload(payload)
    }
  }
}

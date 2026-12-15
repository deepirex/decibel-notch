import Foundation
import SwiftUI

// Code shared by the app and its widget.

/// How loud a level is, using the Apple Watch's 80 dB line as the first warning.
enum Loudness {
    case quiet, moderate, loud, veryLoud

    init(_ db: Double) {
        switch db {
        case ..<50: self = .quiet
        case ..<80: self = .moderate
        case ..<90: self = .loud
        default: self = .veryLoud
        }
    }

    var title: String {
        switch self {
        case .quiet: return "Quiet"
        case .moderate: return "OK"
        case .loud: return "Loud"
        case .veryLoud: return "Very loud"
        }
    }

    var detail: String {
        switch self {
        case .quiet: return "Like a library or a quiet room."
        case .moderate: return "Everyday sound. Safe for long stretches."
        case .loud: return "Above 80 dB. Long exposure can harm hearing."
        case .veryLoud: return "Above 90 dB. Limit time at this level."
        }
    }
}

enum Palette {
    static let ok = Color(red: 0.36, green: 0.86, blue: 0.52)
    static let loud = Color(red: 1.0, green: 0.74, blue: 0.24)
    static let veryLoud = Color(red: 1.0, green: 0.36, blue: 0.32)

    static func color(for db: Double) -> Color {
        switch Loudness(db) {
        case .quiet, .moderate: return ok
        case .loud: return loud
        case .veryLoud: return veryLoud
        }
    }
}


/// What the app hands to the widget. Widgets can't use the microphone, so the app saves
/// this small file about once a minute and the widget draws from it.
struct WidgetSnapshot: Codable {
    struct Minute: Codable {
        let date: Date
        let db: Double
    }

    var updated: Date
    var isListening: Bool
    var level: Double
    var todayAverage: Double
    var todayPeak: Double
    /// One average per minute, oldest first, up to the last hour.
    var lastHour: [Minute]

    /// ~/Library/Application Support/Decibel/widget.json, in the real home folder.
    /// The widget runs in a sandbox, where the usual home-folder lookup points elsewhere.
    static var fileURL: URL {
        let home: String
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            home = String(cString: dir)
        } else {
            home = NSHomeDirectory()
        }
        return URL(fileURLWithPath: home)
            .appendingPathComponent("Library/Application Support/Decibel/widget.json")
    }

    static func load() -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        guard let data = try? encoder.encode(self) else { return }
        let url = Self.fileURL
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}

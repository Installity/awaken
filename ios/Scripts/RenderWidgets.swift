import AppKit
import AwakenCore
import SwiftUI
import WidgetKit

@main
struct RenderWidgets {
    @MainActor
    static func main() throws {
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let day = calendar.startOfDay(for: .now)
        func time(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
        }

        let normal = WidgetLayoutContent(snapshot: .sample, date: time(10, 20), calendar: calendar)
        let nights = [360, 360, 365].enumerated().map { offset, minutes in
            let wake = calendar.date(byAdding: .day, value: -offset, to: time(12, 45))!
            return SleepNight(
                date: calendar.startOfDay(for: wake), bedtime: wake.addingTimeInterval(Double(-minutes) * 60),
                wakeTime: wake, sleptMinutes: minutes
            )
        }
        let long = WidgetLayoutContent(
            snapshot: WidgetSnapshot(nights: nights, needMinutes: 840, calendar: calendar),
            date: time(20, 0), calendar: calendar
        )
        let calibration = SleepDebtCalibration(targetMinutes: 630, date: day, nights: nights, calendar: calendar)
        let calibrated = WidgetLayoutContent(
            snapshot: WidgetSnapshot(nights: nights, calibration: calibration, calendar: calendar),
            date: time(17, 0), calendar: calendar
        )
        let fixtures: [(String, WidgetLayoutContent, DynamicTypeSize)] = [
            ("Normal", normal, .large),
            ("Calibrated", calibrated, .large),
            ("Long", long, .large),
            ("Accessibility", long, .accessibility5),
            ("Empty", .empty(at: day), .accessibility5),
        ]
        let sizes: [(WidgetFamily, String, CGFloat, CGFloat)] = [
            (.systemSmall, "Small", 155, 155), (.systemSmall, "Small", 170, 170),
            (.systemMedium, "Medium", 329, 155), (.systemMedium, "Medium", 364, 170),
            (.systemLarge, "Large", 329, 345), (.systemLarge, "Large", 364, 382),
        ]

        for (family, name, width, height) in sizes {
            for (fixture, content, typeSize) in fixtures {
                let view = AwakenWidgetContent(family: family, content: content)
                    .padding(16)
                    .frame(width: width, height: height)
                    .background { AwakenWidgetBackdrop() }
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .environment(\.colorScheme, .dark)
                    .environment(\.dynamicTypeSize, typeSize)
                    .environment(\.widgetPreviewTextScale, typeSize.isAccessibilitySize ? 2.4 : 1)
                    .environment(\.locale, Locale(identifier: "en_US"))
                let renderer = ImageRenderer(content: view)
                renderer.scale = 3
                guard let image = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { throw CocoaError(.fileWriteUnknown) }
                let label = "Awaken-\(name)-\(Int(width))x\(Int(height))-\(fixture)"
                try png.write(to: output.appendingPathComponent("\(label).png"))
                print("Rendered \(label): \(image.width) × \(image.height)")
            }
        }
    }
}

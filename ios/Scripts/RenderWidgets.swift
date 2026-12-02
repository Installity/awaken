import AppKit
import AwakenCore
import SwiftUI
import WidgetKit

@main
struct RenderWidgets {
    @MainActor
    static func main() throws {
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let date = Calendar.current.nextDate(
            after: .now, matching: DateComponents(hour: 10, minute: 20, second: 0), matchingPolicy: .nextTime
        )!
        let sizes: [(WidgetFamily, String, CGFloat, CGFloat)] = [
            (.systemSmall, "Awaken-Small", 158, 158),
            (.systemMedium, "Awaken-Medium", 338, 158),
            (.systemLarge, "Awaken-Large", 338, 354),
        ]

        for (family, name, width, height) in sizes {
            let view = AwakenWidgetContent(family: family, content: .init(snapshot: .sample, date: date))
                .padding(16)
                .frame(width: width, height: height)
                .background { AwakenWidgetBackdrop() }
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .environment(\.colorScheme, .dark)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3
            guard let image = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else { throw CocoaError(.fileWriteUnknown) }
            try png.write(to: output.appendingPathComponent("\(name).png"))
            print("Rendered \(name): \(image.width) × \(image.height)")
        }
    }
}

import SwiftUI

enum NightPalette {
    static let canvas = Color(red: 0.038, green: 0.052, blue: 0.115)
    static let panel = Color(red: 0.083, green: 0.109, blue: 0.208)
    static let raised = Color(red: 0.141, green: 0.174, blue: 0.320)
    static let ink = Color(red: 0.953, green: 0.958, blue: 1)
    static let quiet = Color(red: 0.720, green: 0.765, blue: 0.879)
    static let sky = Color(red: 0.651, green: 0.796, blue: 1)
    static let lavender = Color(red: 0.758, green: 0.709, blue: 1)
    static let mint = Color(red: 0.651, green: 0.890, blue: 0.827)
    static let amber = Color(red: 1, green: 0.827, blue: 0.619)
    static let coral = Color(red: 1, green: 0.722, blue: 0.696)
    static let line = sky.opacity(0.19)
}

struct NightSky: View {
    private static let stars: [(CGFloat, CGFloat, CGFloat)] = [
        (0.08, 0.20, 1), (0.17, 0.07, 1.5), (0.36, 0.22, 1),
        (0.82, 0.12, 1.5), (0.92, 0.24, 1), (0.72, 0.34, 1),
        (0.63, 0.05, 1), (0.51, 0.29, 1.3), (0.97, 0.40, 1)
    ]

    var body: some View {
        ZStack {
            NightPalette.canvas
            RadialGradient(
                colors: [Color(red: 0.18, green: 0.22, blue: 0.42), NightPalette.canvas],
                center: .topTrailing, startRadius: 20, endRadius: 480
            )
            Canvas { context, size in
                for (x, y, radius) in Self.stars {
                    let star = CGRect(x: size.width * x, y: size.height * y, width: radius, height: radius)
                    context.fill(Path(ellipseIn: star), with: .color(NightPalette.sky.opacity(0.50)))
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct AwakenPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                content
            }
            .frame(maxWidth: 560)
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .background { NightSky() }
    }
}

struct AwakenHeading: View {
    let kicker: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AwakenKicker(text: kicker)
            Text(title)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(NightPalette.ink)
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(NightPalette.quiet)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct AwakenKicker: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .tracking(1.6)
            .textCase(.uppercase)
            .foregroundStyle(NightPalette.sky)
    }
}

struct AwakenCardHeading: View {
    let title: String
    let kicker: String
    let icon: String
    var tint: Color = NightPalette.lavender

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                AwakenKicker(text: kicker)
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(NightPalette.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            AwakenTile(icon: icon, tint: tint)
        }
    }
}

struct AwakenTile: View {
    let icon: String
    let tint: Color

    var body: some View {
        Image(systemName: icon)
            .font(.body.weight(.semibold))
            .foregroundStyle(tint)
            .padding(9)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
            .overlay {
                RoundedRectangle(cornerRadius: 11).strokeBorder(tint.opacity(0.22), lineWidth: 1)
            }
            .accessibilityHidden(true)
    }
}

struct AwakenActionStyle: ButtonStyle {
    var prominent = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(prominent ? NightPalette.canvas : NightPalette.sky)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                prominent ? NightPalette.sky : NightPalette.sky.opacity(0.09),
                in: RoundedRectangle(cornerRadius: 13)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 13).strokeBorder(NightPalette.line, lineWidth: 1)
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.52)
    }
}

extension View {
    func awakenCard(glow: Bool = false) -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: 23)
                shape.fill(.linearGradient(
                    colors: [NightPalette.raised, NightPalette.panel],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                if glow {
                    shape.fill(.radialGradient(
                        colors: [NightPalette.lavender.opacity(0.19), .clear],
                        center: .center, startRadius: 4, endRadius: 170
                    ))
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 23).strokeBorder(NightPalette.line, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

import iFanPasteCore
import SwiftUI

// MARK: - Aqua Color Palette (Light & Dark + Multi-Tint Gel)

struct AquaPalette {
    let tint: AquaGelTint
    let colorScheme: ColorScheme

    var isDark: Bool { colorScheme == .dark }

    // MARK: Gel Button / Accent Colors (with classic Aqua bottom caustic lift!)

    var gelTop: Color {
        switch (tint, isDark) {
        case (.graphite, false): return Color(red: 0.45, green: 0.49, blue: 0.54)
        case (.graphite, true):  return Color(red: 0.34, green: 0.38, blue: 0.43)

        case (.jade, false):     return Color(red: 0.08, green: 0.54, blue: 0.44)
        case (.jade, true):      return Color(red: 0.07, green: 0.46, blue: 0.38)

        case (.amber, false):    return Color(red: 0.80, green: 0.46, blue: 0.08)
        case (.amber, true):     return Color(red: 0.72, green: 0.40, blue: 0.07)

        case (.rose, false):     return Color(red: 0.78, green: 0.24, blue: 0.38)
        case (.rose, true):      return Color(red: 0.68, green: 0.20, blue: 0.34)

        case (.amethyst, false): return Color(red: 0.46, green: 0.28, blue: 0.72)
        case (.amethyst, true):  return Color(red: 0.40, green: 0.24, blue: 0.64)

        case (.cobalt, false):   return Color(red: 0.14, green: 0.44, blue: 0.86)
        case (.cobalt, true):    return Color(red: 0.12, green: 0.38, blue: 0.78)
        }
    }

    var gelMid: Color {
        switch (tint, isDark) {
        case (.graphite, false): return Color(red: 0.36, green: 0.40, blue: 0.46)
        case (.graphite, true):  return Color(red: 0.27, green: 0.31, blue: 0.36)

        case (.jade, false):     return Color(red: 0.05, green: 0.46, blue: 0.38)
        case (.jade, true):      return Color(red: 0.05, green: 0.38, blue: 0.32)

        case (.amber, false):    return Color(red: 0.74, green: 0.39, blue: 0.05)
        case (.amber, true):     return Color(red: 0.64, green: 0.33, blue: 0.05)

        case (.rose, false):     return Color(red: 0.70, green: 0.18, blue: 0.32)
        case (.rose, true):      return Color(red: 0.59, green: 0.15, blue: 0.28)

        case (.amethyst, false): return Color(red: 0.39, green: 0.21, blue: 0.65)
        case (.amethyst, true):  return Color(red: 0.33, green: 0.18, blue: 0.56)

        case (.cobalt, false):   return Color(red: 0.09, green: 0.36, blue: 0.80)
        case (.cobalt, true):    return Color(red: 0.08, green: 0.30, blue: 0.70)
        }
    }

    /// Luminous lower caustic refraction — brighter than gelMid to recreate classic Mac OS X Aqua internal glow.
    var gelBottom: Color {
        switch (tint, isDark) {
        case (.graphite, false): return Color(red: 0.60, green: 0.65, blue: 0.71)
        case (.graphite, true):  return Color(red: 0.48, green: 0.53, blue: 0.60)

        case (.jade, false):     return Color(red: 0.22, green: 0.76, blue: 0.64)
        case (.jade, true):      return Color(red: 0.16, green: 0.66, blue: 0.56)

        case (.amber, false):    return Color(red: 0.96, green: 0.68, blue: 0.24)
        case (.amber, true):     return Color(red: 0.88, green: 0.58, blue: 0.18)

        case (.rose, false):     return Color(red: 0.94, green: 0.44, blue: 0.56)
        case (.rose, true):      return Color(red: 0.84, green: 0.36, blue: 0.49)

        case (.amethyst, false): return Color(red: 0.68, green: 0.50, blue: 0.92)
        case (.amethyst, true):  return Color(red: 0.58, green: 0.42, blue: 0.84)

        case (.cobalt, false):   return Color(red: 0.36, green: 0.70, blue: 0.98)
        case (.cobalt, true):    return Color(red: 0.28, green: 0.60, blue: 0.92)
        }
    }

    var gelBorder: Color {
        isDark ? gelBottom.opacity(0.55) : gelMid.opacity(0.85)
    }

    var gelGlow: Color {
        gelBottom.opacity(isDark ? 0.38 : 0.32)
    }

    var accentSolid: Color {
        isDark ? gelBottom : gelMid
    }

    // MARK: Neutral Pearl / Smoked Glass Button Colors

    var neutralTop: Color {
        isDark ? Color(white: 0.28) : Color(white: 0.99)
    }

    var neutralMid: Color {
        isDark ? Color(white: 0.21) : Color(white: 0.91)
    }

    var neutralBottom: Color {
        isDark ? Color(white: 0.27) : Color(white: 0.96)
    }

    var neutralBorder: Color {
        isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.24)
    }

    // MARK: Window, Pinstripes & Brushed Chrome Surfaces

    var windowBase: Color {
        isDark ? Color(red: 0.11, green: 0.12, blue: 0.14) : Color(red: 0.93, green: 0.94, blue: 0.95)
    }

    var pinstripeBand: Color {
        isDark ? Color.white.opacity(0.028) : Color.black.opacity(0.032)
    }

    var chromeTop: Color {
        isDark ? Color(red: 0.21, green: 0.22, blue: 0.25) : Color(red: 0.93, green: 0.94, blue: 0.95)
    }

    var chromeMid: Color {
        isDark ? Color(red: 0.16, green: 0.17, blue: 0.19) : Color(red: 0.85, green: 0.86, blue: 0.88)
    }

    var chromeBottom: Color {
        isDark ? Color(red: 0.13, green: 0.14, blue: 0.16) : Color(red: 0.79, green: 0.81, blue: 0.83)
    }

    var wellBackground: Color {
        isDark ? Color(red: 0.085, green: 0.095, blue: 0.11) : Color(red: 0.985, green: 0.988, blue: 0.992)
    }

    var wellBorder: Color {
        isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.18)
    }

    var cardBackground: Color {
        isDark ? Color(white: 0.16, opacity: 0.88) : Color.white.opacity(0.92)
    }

    var cardHoverBackground: Color {
        isDark ? Color(white: 0.21, opacity: 0.94) : Color.white
    }

    var cardSelectedTint: Color {
        gelBottom.opacity(isDark ? 0.24 : 0.15)
    }

    var cardBorder: Color {
        isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.12)
    }

    var primaryText: Color {
        isDark ? Color(white: 0.95) : Color(white: 0.11)
    }

    var secondaryText: Color {
        isDark ? Color(white: 0.67) : Color(white: 0.36)
    }

    var tertiaryText: Color {
        isDark ? Color(white: 0.48) : Color(white: 0.52)
    }

    var etchedDarkLine: Color {
        isDark ? Color.black.opacity(0.65) : Color.black.opacity(0.18)
    }

    var etchedLightLine: Color {
        isDark ? Color.white.opacity(0.08) : Color.white.opacity(0.85)
    }
}

// MARK: - Classic Aqua Pinstripe Canvas

struct AquaPinstripeBackground: View {
    let palette: AquaPalette
    var showPinstripes: Bool = true

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    palette.windowBase,
                    palette.isDark
                        ? Color(red: 0.085, green: 0.095, blue: 0.11)
                        : Color(red: 0.89, green: 0.90, blue: 0.92)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            if showPinstripes {
                Canvas { context, size in
                    var y: CGFloat = 0
                    while y < size.height {
                        let rect = CGRect(x: 0, y: y, width: size.width, height: 1.5)
                        context.fill(Path(rect), with: .color(palette.pinstripeBand))
                        y += 3.5
                    }
                }
                .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - Brushed Satin Metallic Chrome Bar

struct AquaChromeBar<Content: View>: View {
    let palette: AquaPalette
    var edge: VerticalEdge = .top
    @ViewBuilder let content: () -> Content

    enum VerticalEdge {
        case top, bottom
    }

    var body: some View {
        VStack(spacing: 0) {
            if edge == .bottom {
                AquaEtchedDivider(palette: palette)
            }

            content()
                .background(
                    ZStack {
                        LinearGradient(
                            colors: [palette.chromeTop, palette.chromeMid, palette.chromeBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        // Subtle top specular hairline
                        VStack {
                            Rectangle()
                                .fill(Color.white.opacity(palette.isDark ? 0.14 : 0.78))
                                .frame(height: 1)
                            Spacer()
                        }
                    }
                )

            if edge == .top {
                AquaEtchedDivider(palette: palette)
            }
        }
    }
}

// MARK: - Etched 2px Mac OS X Divider

struct AquaEtchedDivider: View {
    let palette: AquaPalette

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(palette.etchedDarkLine).frame(height: 1)
            Rectangle().fill(palette.etchedLightLine).frame(height: 1)
        }
    }
}

// MARK: - Iconic Lickable Aqua Gel Button

enum AquaButtonVariant {
    case gel
    case neutral
    case destructive
}

struct AquaGelButtonStyle: ButtonStyle {
    let palette: AquaPalette
    var variant: AquaButtonVariant = .neutral
    var compact: Bool = false
    var capsule: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: capsule ? 999 : 8, style: .continuous)

        let topColor: Color
        let midColor: Color
        let bottomColor: Color
        let borderColor: Color
        let fgColor: Color

        switch variant {
        case .gel:
            topColor = palette.gelTop
            midColor = palette.gelMid
            bottomColor = palette.gelBottom
            borderColor = palette.gelBorder
            fgColor = .white
        case .destructive:
            topColor = Color(red: 0.80, green: 0.22, blue: 0.24)
            midColor = Color(red: 0.68, green: 0.14, blue: 0.17)
            bottomColor = Color(red: 0.94, green: 0.40, blue: 0.42)
            borderColor = Color(red: 0.56, green: 0.10, blue: 0.13)
            fgColor = .white
        case .neutral:
            topColor = palette.neutralTop
            midColor = palette.neutralMid
            bottomColor = palette.neutralBottom
            borderColor = palette.neutralBorder
            fgColor = palette.primaryText
        }

        return configuration.label
            .font(.system(size: compact ? 11.5 : 12.5, weight: variant == .neutral ? .medium : .semibold))
            .foregroundColor(fgColor)
            .shadow(
                color: variant == .neutral
                    ? (palette.isDark ? Color.black.opacity(0.6) : Color.white.opacity(0.8))
                    : Color.black.opacity(0.38),
                radius: 0.5,
                x: 0,
                y: variant == .neutral ? 0.5 : -0.6
            )
            .padding(.horizontal, compact ? 10 : 14)
            .padding(.vertical, compact ? 4 : 6)
            .background(
                ZStack {
                    // 1. Core translucent gel body with bottom caustic bounce
                    shape.fill(
                        LinearGradient(
                            stops: [
                                .init(color: topColor, location: 0.0),
                                .init(color: midColor, location: 0.50),
                                .init(color: bottomColor, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    // 2. Signature curved top specular glass highlight
                    GeometryReader { geo in
                        let highlightHeight = max(4, geo.size.height * 0.46)
                        RoundedRectangle(cornerRadius: capsule ? highlightHeight : 6, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(variant == .neutral
                                            ? (palette.isDark ? 0.22 : 0.90)
                                            : (palette.isDark ? 0.42 : 0.68)),
                                        Color.white.opacity(variant == .neutral
                                            ? (palette.isDark ? 0.04 : 0.20)
                                            : 0.08)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: highlightHeight)
                            .padding(.horizontal, capsule ? 3.5 : 2)
                            .padding(.top, 1.5)
                    }
                    .clipShape(shape)

                    // 3. Soft internal bottom caustic glow for gel buttons
                    if variant != .neutral {
                        shape.fill(
                            RadialGradient(
                                colors: [Color.white.opacity(0.28), Color.clear],
                                center: .bottom,
                                startRadius: 1,
                                endRadius: 28
                            )
                        )
                    }

                    // 4. Pressed darkening veil
                    if configuration.isPressed {
                        shape.fill(Color.black.opacity(palette.isDark ? 0.22 : 0.14))
                    }

                    // 5. Crisp outer glass rim
                    shape.strokeBorder(borderColor, lineWidth: 0.85)
                }
            )
            .shadow(
                color: variant == .gel
                    ? palette.gelGlow
                    : Color.black.opacity(palette.isDark ? 0.35 : 0.14),
                radius: configuration.isPressed ? 0.5 : 2.2,
                x: 0,
                y: configuration.isPressed ? 0.5 : 1.2
            )
            .offset(y: configuration.isPressed ? 0.6 : 0)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }
}

// MARK: - Aqua Recessed Search Capsule

struct AquaSearchField: View {
    @Binding var text: String
    let palette: AquaPalette
    var placeholder: String = "Search clipboard history…"
    var isFocused: FocusState<Bool>.Binding?

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(palette.secondaryText)

            Group {
                if let isFocused {
                    TextField(placeholder, text: $text)
                        .focused(isFocused)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .textFieldStyle(.plain)
            .font(.system(size: 12.5))
            .foregroundColor(palette.primaryText)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12.5))
                        .foregroundColor(palette.secondaryText)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(
            ZStack {
                Capsule().fill(palette.wellBackground)
                // Inset top shadow (recessed Aqua well effect)
                Capsule()
                    .stroke(Color.black.opacity(palette.isDark ? 0.65 : 0.24), lineWidth: 1.5)
                    .blur(radius: 1.2)
                    .offset(y: 1.0)
                    .mask(Capsule().fill(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)))
                // Crisp outer border
                Capsule()
                    .strokeBorder(palette.wellBorder, lineWidth: 0.85)
            }
        )
        .shadow(color: palette.etchedLightLine, radius: 0, x: 0, y: 1)
    }
}

// MARK: - Aqua Recessed Well Container

struct AquaWell<Content: View>: View {
    let palette: AquaPalette
    var cornerRadius: CGFloat = 11
    var padding: CGFloat = 12
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content()
            .padding(padding)
            .background(
                ZStack {
                    shape.fill(palette.wellBackground)
                    shape
                        .stroke(Color.black.opacity(palette.isDark ? 0.55 : 0.14), lineWidth: 1.5)
                        .blur(radius: 1.2)
                        .offset(y: 1)
                        .mask(shape.fill(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .center)))
                    shape.strokeBorder(palette.wellBorder, lineWidth: 0.85)
                }
            )
            .shadow(color: palette.etchedLightLine, radius: 0, x: 0, y: 1)
    }
}

// MARK: - Aqua Segmented Pill Control

struct AquaSegmentedControl<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let palette: AquaPalette
    var compact: Bool = true
    let label: (Option) -> String
    var icon: ((Option) -> String)? = nil

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = selection == option
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selection = option
                    }
                } label: {
                    HStack(spacing: 4) {
                        if let icon {
                            Image(systemName: icon(option))
                                .font(.system(size: compact ? 10 : 11, weight: .semibold))
                        }
                        Text(label(option))
                            .font(.system(size: compact ? 11 : 12, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundColor(isSelected ? .white : palette.secondaryText)
                    .shadow(
                        color: isSelected ? Color.black.opacity(0.35) : .clear,
                        radius: 0.5,
                        x: 0,
                        y: -0.5
                    )
                    .padding(.horizontal, compact ? 8 : 11)
                    .padding(.vertical, compact ? 4 : 5.5)
                    .frame(maxWidth: .infinity)
                    .background(
                        ZStack {
                            if isSelected {
                                Capsule().fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: palette.gelTop, location: 0.0),
                                            .init(color: palette.gelMid, location: 0.52),
                                            .init(color: palette.gelBottom, location: 1.0)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                VStack {
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [Color.white.opacity(palette.isDark ? 0.36 : 0.62), Color.white.opacity(0.05)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(height: 9)
                                        .padding(.horizontal, 3)
                                        .padding(.top, 1.2)
                                    Spacer(minLength: 0)
                                }
                                Capsule().strokeBorder(palette.gelBorder, lineWidth: 0.7)
                            }
                        }
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .background(
            ZStack {
                Capsule().fill(palette.isDark ? Color.black.opacity(0.36) : Color.black.opacity(0.08))
                Capsule().strokeBorder(palette.wellBorder, lineWidth: 0.75)
            }
        )
        .shadow(color: palette.etchedLightLine, radius: 0, x: 0, y: 1)
    }
}

// MARK: - Aqua Glossy Switch Toggle

struct AquaToggle: View {
    @Binding var isOn: Bool
    let palette: AquaPalette

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                // Track
                ZStack {
                    if isOn {
                        Capsule().fill(
                            LinearGradient(
                                colors: [palette.gelTop, palette.gelMid, palette.gelBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    } else {
                        Capsule().fill(
                            LinearGradient(
                                colors: [
                                    palette.isDark ? Color(white: 0.14) : Color(white: 0.78),
                                    palette.isDark ? Color(white: 0.22) : Color(white: 0.88)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }
                    Capsule().strokeBorder(
                        isOn ? palette.gelBorder : palette.neutralBorder,
                        lineWidth: 0.8
                    )
                }
                .frame(width: 38, height: 21)

                // Glossy pearl thumb
                ZStack {
                    Circle().fill(
                        LinearGradient(
                            colors: [Color.white, Color(white: 0.86), Color(white: 0.96)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.9), Color.clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .padding(1.5)
                    Circle().strokeBorder(Color.black.opacity(0.25), lineWidth: 0.6)
                }
                .frame(width: 17, height: 17)
                .shadow(color: Color.black.opacity(0.28), radius: 1.5, x: 0, y: 1)
                .padding(.horizontal, 2)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Aqua Liquid Gem Tint Swatch

struct AquaGemSwatch: View {
    let tint: AquaGelTint
    let isSelected: Bool
    let colorScheme: ColorScheme
    var size: CGFloat = 24

    var body: some View {
        let swatchPalette = AquaPalette(tint: tint, colorScheme: colorScheme)
        ZStack {
            Circle().fill(
                LinearGradient(
                    stops: [
                        .init(color: swatchPalette.gelTop, location: 0.0),
                        .init(color: swatchPalette.gelMid, location: 0.52),
                        .init(color: swatchPalette.gelBottom, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            // Classic Aqua jewel highlight crescent
            Ellipse()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.85), Color.white.opacity(0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size * 0.62, height: size * 0.34)
                .offset(y: -size * 0.22)

            // Bottom caustic light
            Ellipse()
                .fill(Color.white.opacity(0.32))
                .frame(width: size * 0.48, height: size * 0.20)
                .blur(radius: 1.2)
                .offset(y: size * 0.28)

            Circle()
                .strokeBorder(swatchPalette.gelBorder, lineWidth: 0.85)

            if isSelected {
                Circle()
                    .stroke(swatchPalette.accentSolid, lineWidth: 2)
                    .frame(width: size + 5, height: size + 5)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: swatchPalette.gelGlow, radius: isSelected ? 3.5 : 1.5, x: 0, y: 1)
    }
}

// MARK: - Aqua Pill Badge

struct AquaBadge: View {
    let text: String
    var icon: String? = nil
    let palette: AquaPalette
    var tinted: Bool = false

    var body: some View {
        HStack(spacing: 3.5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 10, weight: .semibold))
        }
        .foregroundColor(tinted ? .white : palette.secondaryText)
        .padding(.horizontal, 7)
        .padding(.vertical, 2.5)
        .background(
            ZStack {
                if tinted {
                    Capsule().fill(
                        LinearGradient(
                            colors: [palette.gelTop, palette.gelMid, palette.gelBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    Capsule().strokeBorder(palette.gelBorder, lineWidth: 0.6)
                } else {
                    Capsule().fill(
                        LinearGradient(
                            colors: [palette.neutralTop, palette.neutralMid],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    Capsule().strokeBorder(palette.neutralBorder, lineWidth: 0.6)
                }
            }
        )
    }
}

// MARK: - Aqua Hex Color Helper

extension Color {
    init?(hexString: String) {
        let cleaned = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return nil
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

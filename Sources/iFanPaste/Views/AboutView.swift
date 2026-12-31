import iFanPasteCore
import SwiftUI

struct AboutView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    private var effectiveColorScheme: ColorScheme {
        appState.resolvedColorScheme(system: colorScheme)
    }

    private var palette: AquaPalette {
        AquaPalette(tint: appState.settings.gelTint, colorScheme: effectiveColorScheme)
    }

    private var versionString: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "Version \(short) (\(build))"
    }

    var body: some View {
        ZStack {
            AquaPinstripeBackground(
                palette: palette,
                showPinstripes: appState.settings.showPinstripes
            )

            VStack(spacing: 14) {
                // Glossy Mac OS X Aqua Gem Icon
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: palette.gelTop, location: 0.0),
                                    .init(color: palette.gelMid, location: 0.50),
                                    .init(color: palette.gelBottom, location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.68), Color.white.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .padding(3)
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                }
                .frame(width: 82, height: 82)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(palette.gelBorder, lineWidth: 1.2)
                )
                .shadow(color: palette.gelGlow, radius: 10, y: 4)

                VStack(spacing: 4) {
                    Text("iFanPaste")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(palette.primaryText)

                    Text(versionString)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(palette.secondaryText)
                }

                AquaWell(palette: palette, padding: 12) {
                    VStack(spacing: 6) {
                        Text("A tactile Mac OS X Aqua pasteboard vault for modern macOS.")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(palette.primaryText)
                            .multilineTextAlignment(.center)

                        Text("AES-256-GCM Keychain Encryption • E2EE iCloud Sync • Light & Dark Aqua")
                            .font(.system(size: 10.5))
                            .foregroundColor(palette.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                }

                Text("Open Source • GNU GPLv3 License")
                    .font(.system(size: 10.5))
                    .foregroundColor(palette.tertiaryText)
            }
            .padding(22)
        }
        .frame(width: 360, height: 310)
        .preferredColorScheme(appState.preferredColorScheme)
    }
}

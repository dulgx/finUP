import SwiftUI

// Shared pieces of the onboarding, sign-in and lock screens.

// MARK: - Wordmark

/// "Fin" in heavy italic navy, "UP" on the mint→green plate — the logo, built from type.
struct FinUPWordmark: View {
    var size: CGFloat = 28

    var body: some View {
        HStack(spacing: 2) {
            Text("Fin")
                .foregroundStyle(AppColors.textPrimary)
            Text("UP")
                .foregroundStyle(AppColors.textOnPrimary)
                .padding(.horizontal, size * 0.18)
                .background(
                    LinearGradient(colors: [AppColors.mint, AppColors.primaryFill],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: AppRadius.shape(size * 0.22))
        }
        .font(.system(size: size, weight: .black).italic())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("FinUP")
    }
}

// MARK: - Header

/// Kicker + heavy italic title + supporting line, the opener of every auth screen.
struct AuthHeader: View {
    let kicker: String
    let title: String
    var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Kicker(text: kicker)
            Text(title)
                .font(AppTypography.heroTitle)
                .foregroundStyle(AppColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let message {
                Text(message)
                    .font(AppTypography.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Passcode dots

/// Four dots that fill as digits are entered; shake and turn red on a wrong passcode.
struct PasscodeDots: View {
    let count: Int
    var length = Passcode.length
    var hasError = false
    /// Increment to shake.
    var shakes = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            ForEach(0..<length, id: \.self) { index in
                Circle()
                    .fill(fill(index))
                    .overlay(Circle().strokeBorder(stroke, lineWidth: index < count ? 0 : 1.5))
                    .frame(width: 16, height: 16)
            }
        }
        .modifier(ShakeEffect(travel: reduceMotion ? 0 : 10, animatableData: CGFloat(shakes)))
        .animation(reduceMotion ? nil : .linear(duration: 0.4), value: shakes)
        .animation(reduceMotion ? nil : AppMotion.micro, value: count)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Нууц код")
        .accessibilityValue("\(count) / \(length) орон")
    }

    private var stroke: Color { hasError ? AppColors.danger.text : AppColors.hairline }

    private func fill(_ index: Int) -> Color {
        guard index < count else { return .clear }
        return hasError ? AppColors.danger.text : AppColors.textPrimary
    }
}

private struct ShakeEffect: GeometryEffect {
    var travel: CGFloat
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(animatableData * .pi * 4), y: 0))
    }
}

// MARK: - Passcode pad

/// Custom numeric keypad: the system keyboard would cover the dots and show a text cursor.
/// The bottom-left key is Face ID when offered, the bottom-right is delete.
struct PasscodePad: View {
    @Binding var value: String
    var length = Passcode.length
    var isDisabled = false
    var biometricSymbol: String?
    var biometricLabel: String?
    var onBiometric: (() -> Void)?

    private let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]]

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: AppSpacing.xl) {
                    ForEach(row, id: \.self) { digitKey($0) }
                }
            }
            HStack(spacing: AppSpacing.xl) {
                if let biometricSymbol, let onBiometric {
                    iconKey(biometricSymbol, label: biometricLabel ?? "Face ID", action: onBiometric)
                } else {
                    Color.clear.frame(width: Self.keySize, height: Self.keySize)
                }
                digitKey("0")
                iconKey("delete.left", label: "Устгах") {
                    if !value.isEmpty { value.removeLast() }
                }
                .opacity(value.isEmpty ? 0.35 : 1)
                .disabled(value.isEmpty)
            }
        }
        .disabled(isDisabled)
        .sensoryFeedback(.selection, trigger: value)
    }

    static let keySize: CGFloat = 76

    private func digitKey(_ digit: String) -> some View {
        Button {
            guard value.count < length else { return }
            value.append(digit)
        } label: {
            Text(digit)
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundStyle(AppColors.textPrimary)
                .frame(width: Self.keySize, height: Self.keySize)
                .background(AppColors.surface, in: Circle())
                .overlay(Circle().strokeBorder(AppColors.hairline, lineWidth: 1))
        }
        .buttonStyle(PadKeyStyle())
        .accessibilityLabel(digit)
    }

    private func iconKey(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: AppIconSize.xl, weight: .medium))
                .foregroundStyle(AppColors.textPrimary)
                .frame(width: Self.keySize, height: Self.keySize)
                .contentShape(Circle())
        }
        .buttonStyle(PadKeyStyle())
        .accessibilityLabel(label)
    }
}

private struct PadKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(AppMotion.press, value: configuration.isPressed)
    }
}

// MARK: - Legal document sheet (FR-007)

struct LegalDocumentSheet: View {
    let document: RequiredConsent
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    Kicker(text: "Хувилбар \(document.version)")
                    Text(document.summary)
                        .font(AppTypography.body)
                        .foregroundStyle(AppColors.textPrimary)
                    Text("Баримт бичгийн бүрэн эх баримт бичгийн үйлчилгээтэй холбогдсоны дараа энд харагдана.")
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                }
                .padding(AppSpacing.screenMargin)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(AppColors.background)
            .navigationTitle(document.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Хаах") { dismiss() } }
            }
        }
    }
}

/// Public documents reachable before sign-in (FR-007). Served by the document service later.
enum PublicDocuments {
    static let all = MockAuthRepository.consents
}

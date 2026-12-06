import SwiftUI

/// Transaction details and receipt (FR-156, FR-158).
struct TransactionDetailView: View {
    let transaction: Transaction

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                hero
                if let note = statusNote {
                    InlineNotice(tone: transaction.status.badge.tone, systemImage: transaction.status.badge.systemImage,
                                 text: note)
                }
                details
                if transaction.hasReceipt {
                    ShareLink(item: transaction.receiptText(),
                              subject: Text("Гүйлгээний баримт"),
                              preview: SharePreview("Гүйлгээний баримт · \(transaction.reference)")) {
                        Label("Баримт хуваалцах", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.app(.secondary))
                }
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationTitle(transaction.hasReceipt ? "Баримт" : "Гүйлгээ")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { DiscreetModeToggle() }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack {
                BentoCardHeader(title: transaction.kind.title, systemImage: transaction.kind.systemImage)
                Spacer()
                StatusBadge(transaction.status)
            }
            AmountView(value: transaction.amount, font: AppTypography.display, signed: true)
            Text(transaction.title)
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
        }
        .bentoCard(.featured)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            CopyableValueRow(label: "Лавлах дугаар", value: transaction.reference)
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Огноо", value: RepaymentDateFormat.dateTime(transaction.date))
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Төрөл", value: transaction.kind.title)
            if let method = transaction.methodTitle {
                Divider().overlay(AppColors.hairline)
                DetailRow(label: "Төлбөрийн хэрэгсэл", value: method)
            }
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Зээлийн гэрээ", value: transaction.loanContractNumber, monospaced: true)
            Divider().overlay(AppColors.hairline)
            HStack {
                Text("Төлөв")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
                Spacer()
                StatusBadge(transaction.status)
            }
            .frame(minHeight: AppHitTarget.minimum)
            .accessibilityElement(children: .combine)
        }
        .bentoCard()
    }

    /// Explains non-final and unsuccessful states. Processing is never presented as paid (FR-141).
    private var statusNote: String? {
        switch transaction.status {
        case .created, .pending, .processing:
            "Гүйлгээ боловсруулагдаж байна. Зээлийн систем баталгаажуулмагц таны хуваарьт тусгагдана."
        case .failed:
            "Гүйлгээ амжилтгүй болсон. Таны данснаас мөнгө хасагдаагүй."
        case .expired:
            "Төлбөрийн хүсэлтийн хугацаа дууссан. Мөнгө хасагдаагүй."
        case .reversed:
            "Гүйлгээ буцаагдсан. Дэлгэрэнгүйг лавлах дугаараар тусламжийн төвөөс лавлана уу."
        case .refunded:
            "Мөнгийг таны данс руу буцаан олгосон."
        case .unknown:
            "Гүйлгээний төлөв тодорхойгүй байна. Лавлах дугаараар тусламжийн төвд хандана уу."
        case .succeeded:
            nil
        }
    }
}

#Preview("Succeeded") {
    NavigationStack {
        TransactionDetailView(transaction: try! MockTransactionRepository().list()[2])
    }
}

#Preview("Processing") {
    NavigationStack {
        TransactionDetailView(transaction: try! MockTransactionRepository().list()[0])
    }
}

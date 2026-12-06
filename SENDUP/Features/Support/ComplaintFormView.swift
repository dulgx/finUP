import SwiftUI
import UIKit

/// Гомдол, хүсэлт илгээх — presented as a sheet with its own `NavigationStack` (FR-183 … FR-187).
struct ComplaintFormView: View {
    @State private var viewModel: ComplaintFormViewModel
    @State private var confirmsDiscard = false
    @State private var showsAttachmentNotice = false
    @FocusState private var focus: ComplaintField?
    private let onSubmitted: (SupportTicket) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(repository: any SupportRepository, onSubmitted: @escaping (SupportTicket) -> Void = { _ in }) {
        _viewModel = State(initialValue: ComplaintFormViewModel(repository: repository))
        self.onSubmitted = onSubmitted
    }

    var body: some View {
        NavigationStack {
            Group {
                if let ticket = viewModel.submittedTicket {
                    ComplaintSubmittedView(ticket: ticket) { dismiss() }
                        .transition(.opacity)
                } else {
                    form
                }
            }
            .animation(AppMotion.resolved(AppMotion.standard, reduceMotion: reduceMotion),
                       value: viewModel.submittedTicket)
            .background(AppColors.background)
            .navigationTitle(viewModel.submittedTicket == nil ? "Гомдол, хүсэлт" : "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .interactiveDismissDisabled(viewModel.hasChanges && viewModel.submittedTicket == nil)
        .onChange(of: viewModel.submittedTicket) { _, ticket in
            if let ticket { onSubmitted(ticket) }
        }
        .sensoryFeedback(.success, trigger: viewModel.submittedTicket != nil) { _, new in new }
        .alert("Илгээж чадсангүй", isPresented: submitErrorBinding, presenting: viewModel.submitError) { _ in
            Button("Ойлголоо", role: .cancel) {}
        } message: { error in
            Text("\(error.message)\nЛавлах код: \(error.reference)")
        }
    }

    // MARK: Form

    private var form: some View {
        Form {
            Section {
                Picker("Ангилал", selection: categoryBinding) {
                    Text("Сонгох").tag(ComplaintCategory?.none)
                    ForEach(ComplaintCategory.allCases) { Text($0.title).tag(Optional($0)) }
                }
                .pickerStyle(.navigationLink)
                fieldError(.category)
            } header: {
                sectionHeader("Ангилал")
            }

            Section {
                TextField("Жишээ нь: Төлбөр давхар хасагдсан", text: subjectBinding)
                    .focused($focus, equals: .subject)
                    .submitLabel(.next)
                    .onSubmit { focus = .description }
                    .accessibilityLabel("Гарчиг")
                fieldError(.subject)
            } header: {
                sectionHeader("Гарчиг")
            }

            Section {
                TextEditor(text: descriptionBinding)
                    .focused($focus, equals: .description)
                    .frame(minHeight: 140)
                    .accessibilityLabel("Дэлгэрэнгүй тайлбар")
                    .accessibilityValue(viewModel.draft.description.isEmpty ? "Хоосон" : viewModel.draft.description)
                    .overlay(alignment: .topLeading) {
                        if viewModel.draft.description.isEmpty {
                            Text("Юу болсныг, хэзээ болсныг дэлгэрэнгүй бичнэ үү.")
                                .font(AppTypography.body)
                                .foregroundStyle(AppColors.textSecondary)
                                .padding(.top, AppSpacing.xs)
                                .padding(.leading, AppSpacing.xxs)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                fieldError(.description)
            } header: {
                sectionHeader("Дэлгэрэнгүй")
            } footer: {
                HStack(alignment: .top) {
                    Text("Нууц үг, картын дугаар, нэг удаагийн код бүү бичээрэй.")
                    Spacer(minLength: AppSpacing.sm)
                    Text("\(viewModel.draft.description.count) / \(ComplaintValidation.descriptionLimit)")
                        .monospacedDigit()
                        .accessibilityLabel("\(viewModel.remainingCharacters) тэмдэгт үлдсэн")
                }
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
            }

            Section {
                Button {
                    showsAttachmentNotice = true
                } label: {
                    Label("Зураг, баримт хавсаргах", systemImage: "paperclip")
                        .foregroundStyle(AppColors.primaryText)
                        .frame(minHeight: AppHitTarget.minimum, alignment: .leading)
                }
            } header: {
                sectionHeader("Хавсралт (заавал биш)")
            } footer: {
                Text("JPG, PNG, PDF · нэг файл 5 MB хүртэл · \(ComplaintValidation.attachmentLimit) хүртэл файл")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            AppButton(title: "Илгээх", systemImage: "paperplane.fill", isLoading: viewModel.isSubmitting) {
                focus = nil
                Task {
                    await viewModel.submit()
                    if viewModel.submittedTicket == nil { focus = firstInvalidField }
                }
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.vertical, AppSpacing.sm)
            .background(AppColors.background)
        }
        .alert("Удахгүй", isPresented: $showsAttachmentNotice) {
            Button("Ойлголоо", role: .cancel) {}
        } message: {
            Text("Файл хавсаргах боломж удахгүй нэмэгдэнэ. Одоогоор help@sendup.mn хаягаар илгээх боломжтой.")
        }
    }

    @ViewBuilder private func fieldError(_ field: ComplaintField) -> some View {
        if let message = viewModel.visibleIssue(field) {
            Label(message, systemImage: "exclamationmark.circle.fill")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.danger.text)
                .accessibilityLabel("Алдаа: \(message)")
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(AppTypography.supporting.weight(.semibold))
            .foregroundStyle(AppColors.textSecondary)
    }

    private var firstInvalidField: ComplaintField? {
        // Category is a picker, not a text field — focus starts at the first text input.
        [ComplaintField.subject, .description].first { viewModel.issues[$0] != nil }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if viewModel.submittedTicket == nil {
            ToolbarItem(placement: .cancellationAction) {
                Button("Болих") {
                    if viewModel.hasChanges { confirmsDiscard = true } else { dismiss() }
                }
                .confirmationDialog("Бичсэн мэдээллээ устгах уу?", isPresented: $confirmsDiscard,
                                    titleVisibility: .visible) {
                    Button("Устгаад гарах", role: .destructive) { dismiss() }
                    Button("Үргэлжлүүлэх", role: .cancel) {}
                }
            }
        }
    }

    // MARK: Bindings

    private var categoryBinding: Binding<ComplaintCategory?> {
        Binding(get: { viewModel.draft.category }, set: { viewModel.setCategory($0) })
    }

    private var subjectBinding: Binding<String> {
        Binding(get: { viewModel.draft.subject }, set: { viewModel.setSubject($0) })
    }

    private var descriptionBinding: Binding<String> {
        Binding(get: { viewModel.draft.description }, set: { viewModel.setDescription($0) })
    }

    private var submitErrorBinding: Binding<Bool> {
        Binding(get: { viewModel.submitError != nil }, set: { if !$0 { viewModel.submitError = nil } })
    }
}

// MARK: - Success (FR-184)

private struct ComplaintSubmittedView: View {
    let ticket: SupportTicket
    let onDone: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.lg) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(AppColors.success.text)
                    .accessibilityHidden(true)
                Text("Хүсэлт хүлээн авлаа")
                    .font(AppTypography.heroTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .multilineTextAlignment(.center)

                VStack(spacing: AppSpacing.xs) {
                    Text("Лавлах дугаар")
                        .font(AppTypography.caption.weight(.semibold))
                        .foregroundStyle(AppColors.textSecondary)
                    Text(ticket.reference)
                        .font(AppTypography.metric.monospaced())
                        .foregroundStyle(AppColors.textPrimary)
                        .textSelection(.enabled)
                    Button {
                        UIPasteboard.general.string = ticket.reference
                    } label: {
                        Label("Хуулах", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.app(.tertiary, fullWidth: false))
                    .accessibilityLabel("Лавлах дугаарыг хуулах")
                }
                .frame(maxWidth: .infinity)
                .bentoCard(.featured)
                .accessibilityElement(children: .contain)

                if let note = ticket.latestNote {
                    Text(note)
                        .font(AppTypography.supporting)
                        .foregroundStyle(AppColors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                Text("Төлөвийг Тусламж → Миний хүсэлтүүд хэсгээс харна.")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .multilineTextAlignment(.center)

                AppButton(title: "Хаах", action: onDone)
                    .padding(.top, AppSpacing.sm)
            }
            .padding(AppSpacing.screenMargin)
            .padding(.top, AppSpacing.xl)
        }
    }
}

#Preview("Complaint form") {
    ComplaintFormView(repository: MockSupportRepository(latency: .milliseconds(400)))
}
#Preview("Complaint form — submit fails") {
    ComplaintFormView(repository: MockSupportRepository(latency: .milliseconds(400), failSubmissions: true))
}

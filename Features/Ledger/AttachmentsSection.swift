import SwiftUI
import PhotosUI
import CryptoKit

/// §8's client (backend §6): photos pinned to a record. One shared section
/// serves the debt, expense and notebook detail screens.
///
/// Availability follows the house pattern — the first list load that meets a
/// 404 latches the feature off for the session, and no attachment UI renders
/// anywhere. Content only ever loads through the signed-URL redirect
/// (`GET /attachments/{id}` → 302), lazily, per §6's existence-vs-content rule.
@MainActor
final class RecordAttachmentsModel: ObservableObject {
    /// `nonisolated` because the downscale that reads it runs off the main actor.
    nonisolated static let maxPixelSize: CGFloat = 2048
    static let perRecordLimit = 3

    @Published private(set) var attachments: [RecordAttachment] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isUploading = false
    @Published private(set) var hasLoaded = false
    @Published private(set) var isUnavailable = false
    @Published var errorMessage: String?

    private let apiClient: APIClient
    private let idempotencyStore: CashLoanIdempotencyStore
    private let attachableType: RecordAttachment.AttachableType
    private let attachableId: Int

    init(
        attachableType: RecordAttachment.AttachableType,
        attachableId: Int,
        apiClient: APIClient = .shared,
        idempotencyStore: CashLoanIdempotencyStore = .shared
    ) {
        self.attachableType = attachableType
        self.attachableId = attachableId
        self.apiClient = apiClient
        self.idempotencyStore = idempotencyStore
    }

    func loadInitial() async {
        // The clear sits AFTER the guard deliberately: once the roster is read
        // this call is spent, and clearing above the guard would swallow the
        // sentence an upload or a delete just wrote into the same slot.
        guard !isLoading, !hasLoaded else { return }
        // A retry has to be able to succeed OUT of its own banner. Without this,
        // the attempt that finally read the roster left the failed attempt's
        // sentence on screen underneath a gallery that had just loaded.
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            let page: RecordAttachmentsPage = try await apiClient.request(
                .recordAttachments(
                    attachableType: attachableType.rawValue,
                    attachableId: attachableId
                )
            )
            attachments = page.items
            hasLoaded = true
            isUnavailable = false
        } catch {
            // 404: the routes don't exist yet. 405: the URI exists for POST
            // but the server shipped §6 without the list route — either way
            // the client cannot DISCOVER photos, and a gallery it cannot read
            // must not accept uploads it can never show back (they would march
            // into `attachment.limit_reached` against a visibly empty wall).
            if case APIError.serverError(let payload) = error,
               payload.status == 404 || payload.status == 405 {
                isUnavailable = true
                hasLoaded = true
                return
            }
            // Anything else — a timeout, a 500, a 403 — leaves `attachments`
            // empty and `hasLoaded` false, which is a record that HAS evidence
            // photos rendering an empty strip. It has to say so in the slot the
            // section already draws, or the gallery quietly claims there is
            // nothing to see. `visibleMessage` answers nil for a cancellation,
            // so leaving the screen mid-load still says nothing.
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    func upload(imageData: Data) async -> Bool {
        errorMessage = nil
        isUploading = true
        defer { isUploading = false }
        // One photo = one intent, keyed on the BYTES: a timeout retried with
        // the same picked image replays server-side instead of duplicating,
        // while a genuinely different photo is a new intent (§1.2 discipline).
        let digest = SHA256.hash(data: imageData).prefix(8)
            .map { String(format: "%02x", $0) }.joined()
        let intent = "attachment-upload|v1|\(attachableType.rawValue)|\(attachableId)|\(digest)"
        do {
            let response: APIResponse<RecordAttachment> = try await apiClient.uploadMultipart(
                .attachments,
                fileData: imageData,
                fileName: "photo.jpg",
                mimeType: "image/jpeg",
                fields: [
                    "attachable_type": attachableType.rawValue,
                    "attachable_id": String(attachableId),
                ],
                headers: [APIClientHeaders.idempotencyKey: idempotencyStore.key(for: intent)]
            )
            idempotencyStore.clear(for: intent)
            attachments.append(response.data)
            return true
        } catch {
            if case APIError.serverError(let payload) = error {
                if payload.status == 404 || payload.status == 405 {
                    isUnavailable = true
                }
                // Terminal refusals spend the key; network failures keep it
                // so the same re-picked photo replays.
                switch payload.status {
                case 403, 404, 409, 413, 422:
                    idempotencyStore.clear(for: intent)
                default:
                    break
                }
            }
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return false
        }
    }

    func delete(attachmentId: Int) async -> Bool {
        errorMessage = nil
        do {
            try await apiClient.requestVoid(.attachment(id: attachmentId), method: "DELETE")
            attachments.removeAll { $0.id == attachmentId }
            return true
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return false
        }
    }

    /// Content, through the signed-URL redirect. URLSession follows the 302
    /// transparently, so the bytes come back in one call.
    func loadImageData(attachmentId: Int) async -> Data? {
        try? await apiClient.requestData(.attachment(id: attachmentId))
    }

    /// §6's client-side downscale: ≤2048px on the long edge, re-encoded jpeg.
    /// Run BEFORE upload so a 12MP receipt shot does not spend 8MB of the
    /// user's data plan on a 5MB-capped route.
    nonisolated static func downscaledJpeg(from data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let longEdge = max(image.size.width, image.size.height)
        guard longEdge > maxPixelSize else {
            return image.jpegData(compressionQuality: 0.85)
        }
        let scale = maxPixelSize / longEdge
        let targetSize = CGSize(
            width: (image.size.width * scale).rounded(),
            height: (image.size.height * scale).rounded()
        )
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: 0.85)
    }
}

/// The section itself: thumbnails, an add button while under the limit, a
/// full-screen viewer, delete for what the server allows deleted.
struct RecordAttachmentsSection: View {
    @ObservedObject var model: RecordAttachmentsModel
    /// Uploading to a money record is a write; the caller supplies the gate.
    let performWrite: (@escaping () -> Void) -> Void

    @State private var pickerItem: PhotosPickerItem?
    @State private var viewerAttachment: RecordAttachment?
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    var body: some View {
        if !model.isUnavailable {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("attachments_section_title".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)

                if let error = model.errorMessage {
                    // Retry belongs to the roster READ alone. A first read that
                    // failed leaves `hasLoaded` false, which is also what hides
                    // the add tile below — so a single timed-out GET took the
                    // upload path away for the rest of the visit with nothing on
                    // screen to ask again. An upload or a delete that failed
                    // leaves `hasLoaded` true and its own affordance in place,
                    // and re-reading the list would not answer it (the load is
                    // spent, so the button would do literally nothing): that
                    // sentence states itself and carries no button.
                    if model.hasLoaded {
                        AppErrorBanner(message: error)
                    } else {
                        AppErrorBanner(
                            message: error,
                            onRetry: { Task { await model.loadInitial() } }
                        )
                    }
                }

                ScrollView(.horizontal) {
                    HStack(spacing: AppSpacing.small) {
                        ForEach(Array(model.attachments.enumerated()), id: \.element.id) { index, attachment in
                            AttachmentThumbnail(model: model, attachment: attachment)
                                .onTapGesture { viewerAttachment = attachment }
                                .accessibilityLabel(String(
                                    format: "attachment_accessibility_label".localized,
                                    index + 1,
                                    model.attachments.count
                                ))
                                .accessibilityAddTraits(.isButton)
                        }

                        // `hasLoaded` first: the count is only an answer once the
                        // roster was actually read. Inviting an upload into a list
                        // the client failed to load marches the photo into
                        // `attachment.limit_reached` against a visibly empty wall.
                        if model.hasLoaded,
                           model.attachments.count < RecordAttachmentsModel.perRecordLimit {
                            // Read once, outside the picker's label: the closure is
                            // not main-actor isolated, so touching the model's state
                            // from inside it races the upload that writes it.
                            let isUploading = model.isUploading
                            // No `photoLibrary: .shared()`: that argument opts
                            // into the in-process library and makes iOS demand a
                            // photo-library permission. This picker only ever
                            // calls `loadTransferable(type: Data.self)` and never
                            // touches an asset identifier, so the out-of-process
                            // PHPicker serves it exactly as well while asking the
                            // user for nothing — which is the whole posture this
                            // build is arguing for.
                            PhotosPicker(
                                selection: $pickerItem,
                                matching: .images
                            ) {
                                VStack(spacing: 4) {
                                    if isUploading {
                                        ProgressView()
                                    } else {
                                        Image(systemName: "plus")
                                            .font(.title3.weight(.semibold))
                                    }
                                    Text("attachment_add_button".localized)
                                        .font(.caption2)
                                }
                                .frame(width: 72, height: 72)
                                .foregroundStyle(AppColors.primary)
                                .appSurface(cornerRadius: AppRadius.small, shadow: .none)
                                .contentShape(Rectangle())
                            }
                            .disabled(isUploading)
                        }
                    }
                }
                .appBoundedScroll()
            }
            .padding(AppSpacing.large)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            .task { await model.loadInitial() }
            .onChange(of: pickerItem) { item in
                guard let item else { return }
                pickerItem = nil
                performWrite {
                    Task {
                        guard let raw = try? await item.loadTransferable(type: Data.self),
                              let jpeg = RecordAttachmentsModel.downscaledJpeg(from: raw) else {
                            AppHaptics.error()
                            return
                        }
                        if await model.upload(imageData: jpeg) {
                            AppHaptics.success()
                        } else {
                            AppHaptics.error()
                        }
                    }
                }
            }
            .sheet(item: $viewerAttachment) { attachment in
                AttachmentViewer(
                    model: model,
                    attachment: attachment,
                    performWrite: performWrite
                )
            }
        }
    }
}

/// A lazy thumbnail: the bytes load once, through the signed URL, when the
/// tile first appears.
private struct AttachmentThumbnail: View {
    @ObservedObject var model: RecordAttachmentsModel
    let attachment: RecordAttachment
    @State private var imageData: Data?

    var body: some View {
        Group {
            if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "photo")
                    .font(.title3)
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
        .frame(width: 72, height: 72)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.small))
        // `.frame` positions the glyph, it does not extend the hit region: without
        // this the tap that opens the viewer lands only on the placeholder symbol,
        // ~22pt inside a 72pt tile — for good, since the load never re-fires.
        .contentShape(Rectangle())
        .task {
            guard imageData == nil else { return }
            imageData = await model.loadImageData(attachmentId: attachment.id)
        }
    }
}

/// Full screen, with delete where the server will allow it — the server is the
/// judge (uploader-only, open records), so the button always shows and a
/// refusal explains itself.
private struct AttachmentViewer: View {
    @ObservedObject var model: RecordAttachmentsModel
    let attachment: RecordAttachment
    /// Deleting from a money record is write-tier exactly like uploading to
    /// one (backend §6 runs the same in-action check on both): the delete
    /// rides the same gate the section's caller wrapped uploads in.
    let performWrite: (@escaping () -> Void) -> Void
    @State private var imageData: Data?
    @State private var didFailToLoad = false
    @State private var showDeleteConfirmation = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if let imageData, let image = UIImage(data: imageData) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                } else if didFailToLoad {
                    // `loadImageData` swallows every failure into nil and the load
                    // runs once per presentation, so without this branch a photo
                    // whose signed-URL fetch failed left the reader on a spinner
                    // that never resolved and offered no way to ask again.
                    VStack(spacing: AppSpacing.medium) {
                        Text("attachment_load_failed".localized)
                            .font(.footnote)
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                        Button("retry".localized) {
                            didFailToLoad = false
                            Task {
                                imageData = await model.loadImageData(attachmentId: attachment.id)
                                didFailToLoad = imageData == nil
                            }
                        }
                        .tint(.white)
                    }
                    .padding(AppSpacing.large)
                } else {
                    ProgressView().tint(.white)
                }

                // The section's error slot is behind this sheet, so a delete the
                // server refused — the uploader-only rule, a closed record — used
                // to explain itself to nobody: the button just did nothing.
                if let error = model.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(AppSpacing.large)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("attachment_delete_action".localized)
                }
            }
            .confirmationDialog(
                "attachment_delete_title".localized,
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("attachment_delete_action".localized, role: .destructive) {
                    performWrite {
                        Task {
                            if await model.delete(attachmentId: attachment.id) {
                                AppHaptics.warning()
                                dismiss()
                            } else {
                                AppHaptics.error()
                            }
                        }
                    }
                }
                Button("cancel".localized, role: .cancel) {}
            }
        }
        .task {
            imageData = await model.loadImageData(attachmentId: attachment.id)
            didFailToLoad = imageData == nil
        }
    }
}

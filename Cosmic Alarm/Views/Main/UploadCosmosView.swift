//
//  UploadCosmosView.swift
//  Cosmic Alarm
//

import SwiftUI
import PhotosUI

struct UploadCosmosView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var selectedImage: UIImage?
    @State private var description = ""
    @State private var showPhotoPicker = false
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var isLoading = false
    @State private var showSuccess = false
    @State private var showError = false
    @State private var errorMessage = ""

    private let maxCharacters = 500

    // Check if user can upload (maintainer or uncoupled)
    private var canUploadCosmos: Bool {
        guard let user = appState.currentUser else { return false }
        // User can upload if they are uncoupled or if they are the maintainer
        return user.role == .uncoupled || user.role == .maintainer
    }

    var body: some View {
        NavigationView {
            Group {
                if canUploadCosmos {
                    uploadContent
                } else {
                    maintainerOnlyMessage
                }
            }
            .background(CosmicTheme.Colors.background.ignoresSafeArea())
            .navigationTitle("RENEW COSMOS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: photoPickerItem) { _, newValue in
            loadImage(from: newValue)
        }
        .alert("Cosmos Renewed!", isPresented: $showSuccess) {
            Button("OK") {
                dismiss()
            }
        } message: {
            Text("Your new cosmos is ready for your next alarm.")
        }
        .alert("Upload Failed", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }

    private var uploadContent: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Image selection area
                imageSelectionArea
                    .padding(.top, 20)

                // Description text area
                descriptionArea

                // Send button
                sendButton

                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private var maintainerOnlyMessage: some View {
        VStack(spacing: 24) {
            Spacer()

            // Icon
            Circle()
                .fill(CosmicTheme.Colors.purple.opacity(0.2))
                .frame(width: 80, height: 80)
                .overlay(
                    Image(systemName: "sparkles")
                        .font(.system(size: 32))
                        .foregroundColor(CosmicTheme.Colors.purple)
                )

            // Message
            VStack(spacing: 12) {
                Text("Maintainer Only")
                    .font(CosmicTheme.Typography.heading(24))
                    .foregroundColor(CosmicTheme.Colors.textPrimary)

                Text("Only the maintainer in the partnership can renew the cosmos. Please notify your maintainer to do that.")
                    .font(CosmicTheme.Typography.body())
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var imageSelectionArea: some View {
        PhotosPicker(selection: $photoPickerItem, matching: .images) {
            ZStack {
                if let image = selectedImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: 280)
                        .clipShape(RoundedRectangle(cornerRadius: CosmicTheme.CornerRadius.large))
                } else {
                    RoundedRectangle(cornerRadius: CosmicTheme.CornerRadius.large)
                        .strokeBorder(
                            style: StrokeStyle(lineWidth: 2, dash: [8, 4])
                        )
                        .foregroundColor(CosmicTheme.Colors.purple.opacity(0.5))
                        .frame(height: 280)
                        .background(
                            RoundedRectangle(cornerRadius: CosmicTheme.CornerRadius.large)
                                .fill(CosmicTheme.Colors.cardBackground)
                        )
                        .overlay(
                            VStack(spacing: 12) {
                                Image(systemName: "photo.on.rectangle.angled")
                                    .font(.system(size: 40))
                                    .foregroundColor(CosmicTheme.Colors.purple)

                                Text("Tap to select image")
                                    .font(CosmicTheme.Typography.bodyMedium())
                                    .foregroundColor(CosmicTheme.Colors.textPrimary)

                                Text("Upload a new cosmos image")
                                    .font(CosmicTheme.Typography.caption())
                                    .foregroundColor(CosmicTheme.Colors.textMuted)
                            }
                        )
                }
            }
        }
    }

    private var descriptionArea: some View {
        VStack(alignment: .trailing, spacing: 8) {
            ZStack(alignment: .topLeading) {
                // Background
                RoundedRectangle(cornerRadius: CosmicTheme.CornerRadius.large)
                    .fill(CosmicTheme.Colors.cardBackground)
                    .frame(minHeight: 150)

                // Text editor
                if description.isEmpty {
                    Text("Write your morning note... If you have a partner, tell your partner why this star reminded you of them.")
                        .font(CosmicTheme.Typography.body())
                        .foregroundColor(CosmicTheme.Colors.textMuted)
                        .padding(16)
                }

                TextEditor(text: $description)
                    .font(CosmicTheme.Typography.body())
                    .foregroundColor(CosmicTheme.Colors.textPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(12)
                    .onChange(of: description) { _, newValue in
                        if newValue.count > maxCharacters {
                            description = String(newValue.prefix(maxCharacters))
                        }
                    }
            }
            .frame(minHeight: 150)

            // Character count
            Text("\(description.count)/\(maxCharacters)")
                .font(CosmicTheme.Typography.caption())
                .foregroundColor(CosmicTheme.Colors.textMuted)
                .padding(.trailing, 8)
        }
    }

    private var sendButton: some View {
        VStack(spacing: 12) {
            Button {
                uploadCosmos()
            } label: {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("Renew Cosmos")
                            .font(CosmicTheme.Typography.bodyMedium())
                    }
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(canSend ? CosmicTheme.Colors.accentGradient : LinearGradient(colors: [CosmicTheme.Colors.cardBackgroundLight], startPoint: .leading, endPoint: .trailing))
                .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
            }
            .disabled(!canSend || isLoading)

            Text("If you have a partner, your partner can see the new cosmos content as well.")
                .font(CosmicTheme.Typography.caption())
                .foregroundColor(CosmicTheme.Colors.textMuted)
                .multilineTextAlignment(.center)
        }
    }

    private var canSend: Bool {
        selectedImage != nil && !description.isEmpty
    }

    private func loadImage(from item: PhotosPickerItem?) {
        guard let item = item else { return }

        Task {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                selectedImage = image
            }
        }
    }

    private func uploadCosmos() {
        guard let image = selectedImage else { return }

        isLoading = true

        Task {
            do {
                try await appState.uploadCosmos(image: image, description: description)
                showSuccess = true
            } catch {
                errorMessage = error.localizedDescription
                showError = true
                print("Failed to upload cosmos: \(error)")
            }
            isLoading = false
        }
    }
}

#Preview {
    UploadCosmosView()
        .environmentObject(AppState())
}

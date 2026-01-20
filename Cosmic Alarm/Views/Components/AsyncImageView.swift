//
//  AsyncImageView.swift
//  Cosmic Alarm
//

import SwiftUI
import UIKit

struct AsyncImageView: View {
    let url: String?
    let placeholder: String
    let contentMode: ContentMode

    init(
        url: String?,
        placeholder: String = "photo",
        contentMode: ContentMode = .fill
    ) {
        self.url = url
        self.placeholder = placeholder
        self.contentMode = contentMode
    }

    var body: some View {
        if let urlString = url, let imageUrl = URL(string: urlString) {
            // Handle local file URLs differently from remote URLs
            if imageUrl.isFileURL {
                localImageView(url: imageUrl)
            } else {
                AsyncImage(url: imageUrl) { phase in
                    switch phase {
                    case .empty:
                        ProgressView()
                            .tint(CosmicTheme.Colors.accent)
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: contentMode)
                    case .failure:
                        placeholderView
                    @unknown default:
                        placeholderView
                    }
                }
            }
        } else {
            placeholderView
        }
    }

    @ViewBuilder
    private func localImageView(url: URL) -> some View {
        if let uiImage = UIImage(contentsOfFile: url.path) {
            Image(uiImage: uiImage)
                .resizable()
                .aspectRatio(contentMode: contentMode)
        } else {
            placeholderView
        }
    }

    private var placeholderView: some View {
        Image(systemName: placeholder)
            .font(.system(size: 40))
            .foregroundColor(CosmicTheme.Colors.textMuted)
    }
}

struct ProfileImageView: View {
    let url: String?
    let size: CGFloat

    init(url: String?, size: CGFloat = 100) {
        self.url = url
        self.size = size
    }

    var body: some View {
        Group {
            if let urlString = url, let imageUrl = URL(string: urlString) {
                AsyncImage(url: imageUrl) { phase in
                    switch phase {
                    case .empty:
                        ProgressView()
                            .tint(CosmicTheme.Colors.accent)
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    case .failure:
                        defaultAvatar
                    @unknown default:
                        defaultAvatar
                    }
                }
            } else {
                defaultAvatar
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [CosmicTheme.Colors.purple, CosmicTheme.Colors.accent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 3
                )
        )
    }

    private var defaultAvatar: some View {
        ZStack {
            CosmicTheme.Colors.cardBackground
            Image(systemName: "person.fill")
                .font(.system(size: size * 0.4))
                .foregroundColor(CosmicTheme.Colors.textMuted)
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        ProfileImageView(url: nil, size: 120)
        ProfileImageView(url: "https://example.com/image.jpg", size: 80)
    }
    .padding()
    .cosmicBackground()
}

import SwiftUI
import PhotosUI

struct ContentView: View {
    @State private var photoItem: PhotosPickerItem?
    @State private var originalImage: UIImage?
    @State private var resultImage: UIImage?
    @State private var opacity: Double = 1.0
    @State private var pixelBlockSize: Double = 40
    @State private var isProcessing = false
    @State private var showSavedAlert = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {

                    // Preview: result if we have one, otherwise the original upload
                    if let img = resultImage ?? originalImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 400)
                            .cornerRadius(12)
                    } else {
                        ContentUnavailableView(
                            "No image yet",
                            systemImage: "photo",
                            description: Text("Pick a photo to get started")
                        )
                        .frame(height: 300)
                    }

                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("Upload Image", systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .onChange(of: photoItem) { _, newItem in
                        Task { await loadImage(from: newItem) }
                    }

                    // Ask the opacity (and block size) BEFORE running the effect, as requested
                    if originalImage != nil {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Pixel block size: \(Int(pixelBlockSize)) pt")
                                .font(.subheadline)
                            Slider(value: $pixelBlockSize, in: 4...100, step: 1)

                            Text("Overlay opacity: \(Int(opacity * 100))%")
                                .font(.subheadline)
                            Slider(value: $opacity, in: 0...1)
                        }
                        .padding(.horizontal)

                        Button {
                            runEffect()
                        } label: {
                            if isProcessing {
                                ProgressView()
                                    .frame(maxWidth: .infinity)
                            } else {
                                Label("Apply Pixelize + Hard Light Overlay", systemImage: "wand.and.stars")
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(isProcessing)
                    }

                    if let result = resultImage {
                        Button {
                            UIImageWriteToSavedPhotosAlbum(result, nil, nil, nil)
                            showSavedAlert = true
                        } label: {
                            Label("Save to Photos", systemImage: "square.and.arrow.down")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)
                    }
                }
                .padding()
            }
            .navigationTitle("Pixel Overlay")
            .alert("Saved to Photos", isPresented: $showSavedAlert) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func loadImage(from item: PhotosPickerItem?) async {
        guard let item,
              let data = try? await item.loadTransferable(type: Data.self),
              let uiImage = UIImage(data: data) else { return }
        await MainActor.run {
            originalImage = uiImage
            resultImage = nil
        }
    }

    private func runEffect() {
        guard let originalImage else { return }
        isProcessing = true

        // Snapshot the slider values on the main actor before leaving it,
        // so the detached task doesn't need to touch main-actor state.
        let blockSize = pixelBlockSize
        let currentOpacity = opacity

        Task.detached(priority: .userInitiated) {
            let output = PixelOverlayProcessor.process(
                uiImage: originalImage,
                pixelizeAmount: blockSize,
                opacity: currentOpacity
            )
            await MainActor.run {
                resultImage = output
                isProcessing = false
            }
        }
    }
}

#Preview {
    ContentView()
}

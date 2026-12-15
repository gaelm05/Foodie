//
//  MenuScanButton.swift
//  Foodie
//
//  Created by gael martinez on 12/1/26.
//


import SwiftUI
import PhotosUI
import VisionKit
//to open the menu scanner user can upload photos (mainly for sim testing) or use camera
struct MenuScanButton: View {
    let userID: String

    @State private var showingSourceChoice = false
    @State private var showingCamera = false
    @State private var showingPhotoPicker = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var scannedDishes: [ScannedDish] = []
    @State private var showingReview = false
    @State private var isProcessing = false
    @State private var noTextFound = false

    var body: some View {
        Button { showingSourceChoice = true } label: {
            Group {
                if isProcessing {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "camera.viewfinder")
                        .font(.title2)
                }
            }
            .foregroundStyle(.white)
            .frame(width: 56, height: 56)
            .background(.orange, in: Circle())
            .shadow(radius: 4, y: 2)
        }
        .disabled(isProcessing)
        .padding(20)
        .confirmationDialog("Scan a menu", isPresented: $showingSourceChoice) {
            if VNDocumentCameraViewController.isSupported {
                Button("Scan with camera") { showingCamera = true }
            }
            Button("Choose from photos") { showingPhotoPicker = true }
        }
        .fullScreenCover(isPresented: $showingCamera) {
            DocumentScannerView(
                onScan: { images in
                    showingCamera = false
                    Task { await process(images) }
                },
                onCancel: { showingCamera = false }
            )
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showingPhotoPicker, selection: $photoItems,
                      maxSelectionCount: 5, matching: .images)
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            Task { await loadPhotos(items) }
        }
        .sheet(isPresented: $showingReview) {
            MenuScanReviewView(userID: userID, dishes: scannedDishes)
        }
        .alert("No menu items found", isPresented: $noTextFound) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Try a clearer, well-lit photo of the menu.")
        }
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) async {
        var images: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                images.append(image)
            }
        }
        photoItems = []
        await process(images)
    }

    private func process(_ images: [UIImage]) async {
        isProcessing = true
        defer { isProcessing = false }
        let lines = await MenuScanner.recognizeLines(in: images)
        let dishes = MenuScanner.parse(lines)
        if dishes.isEmpty {
            noTextFound = true
        } else {
            scannedDishes = dishes
            showingReview = true
        }
    }
}

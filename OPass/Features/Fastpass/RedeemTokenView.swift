//
//  RedeemTokenView.swift
//  OPass
//
//  Created by 張智堯 on 2022/3/5.
//  2026 OPass.
//

import AVFoundation
import CodeScanner
import OSLog
import PhotosUI
import SwiftUI

private let logger = Logger(subsystem: "OPassApp", category: "RedeemTokenView")

struct RedeemTokenView: View {

    @EnvironmentObject private var event: EventStore
    @State private var token = ""
    @State private var isRedeeming = false
    @State private var isCameraDenied = [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .video))
    @State private var isCameraSOCPresented = false
    @State private var isManuallySOCPresented = false
    @State private var isHttp403AlertPresented = false
    @State private var isNoQRCodeAlertPresented = false
    @State private var isInvalidTokenAlertPresented = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @AppStorage("HapticFeedback") private var hapticFeedback = true
    @FocusState private var isTokenFieldFocused: Bool
    @Environment(\.colorScheme) private var colorScheme

    private var cardColor: Color {
        colorScheme == .dark ? Color(red: 28/255, green: 28/255, blue: 30/255) : .white
    }

    // MARK: - Views
    var body: some View {
        Form {
            FastPassLogoView()
                .frame(height: UIScreen.main.bounds.width * 0.3)
                .listRowBackground(Image(.appGradientBackground).resizable().brightness(0.1))

            Section {
                Button { isCameraSOCPresented = true } label: {
                    RedeemOptionLabel(title: "Scan QR code with camera", systemImage: "camera.fill", color: .blue)
                }

                PhotosPicker(selection: $selectedPhotoItem, matching: .any(of: [.images, .not(.livePhotos)])) {
                    RedeemOptionLabel(title: "Select a picture to scan QR code", systemImage: "photo.fill", color: .green)
                }
                .alert("No QR code found in picture", isPresented: $isNoQRCodeAlertPresented)

                Button { isManuallySOCPresented = true } label: {
                    RedeemOptionLabel(title: "Enter token manually", systemImage: "keyboard.fill", color: .orange)
                }
            }
        }
        .contentMargins(.top, 10)
        .disabled(isRedeeming)
        .overlay { if isRedeeming { verifyingOverlay } }
        .http403Alert(title: "Couldn't verify your identity", isPresented: $isHttp403AlertPresented)
        .alert("Couldn't verify your identity", message: "Invaild token", isPresented: $isInvalidTokenAlertPresented)
        .slideOverCard(isPresented: $isCameraSOCPresented, backgroundColor: cardColor) { cameraCard }
        .slideOverCard(
            isPresented: $isManuallySOCPresented,
            onDismiss: { UIApplication.endEditing() },
            backgroundColor: cardColor
        ) { manualCard }
        .onChange(of: selectedPhotoItem) {
            guard let item = selectedPhotoItem else { return }
            selectedPhotoItem = nil  // Allows the same picture to be selected again
            Task { await redeem(pictureOf: item) }
        }
    }

    private var verifyingOverlay: some View {
        ZStack {
            Color(.systemBackground)
                .opacity(0.6)
                .ignoresSafeArea()
            ProgressView("Verifying")
                .padding(25)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 15))
        }
    }

    private var cameraCard: some View {
        VStack {
            Text("Fast Pass").font(.largeTitle.bold())
            Text("Scan QR code with camera")

            CodeScannerView(
                codeTypes: [.qr],
                scanMode: .once,
                showViewfinder: false,
                shouldVibrateOnSuccess: hapticFeedback,
                completion: handleScan
            )
            .frame(height: UIScreen.main.bounds.height * 0.25)
            .cornerRadius(20)
            .overlay { if isCameraDenied { cameraDeniedMessage } }

            VStack(alignment: .leading) {
                Text("Scan to get token").bold()
                Text("Please look for the QR code provided by the email and place it in the viewfinder")
                    .foregroundColor(.gray)
            }
        }
    }

    private var cameraDeniedMessage: some View {
        VStack(spacing: 20) {
            Text("Please allow OPass to access your camera under OPass in your device's settings.")
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            Button {
                Constants.openInOS(forURL: URL(string: UIApplication.openSettingsURLString)!)
            } label: {
                Text("Open Settings")
                    .foregroundColor(.blue)
                    .bold()
            }
        }
        .padding(10)
    }

    private var manualCard: some View {
        VStack {
            Text("Fast Pass").font(.largeTitle.bold())
            Text("Enter token manually")

            TextField("Token", text: $token)
                .focused($isTokenFieldFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(10)
                .overlay {
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(
                            isTokenFieldFocused ? .yellow : Color(red: 209/255, green: 209/255, blue: 213/255),
                            lineWidth: isTokenFieldFocused ? 2 : 1
                        )
                }

            Text("Please look for the token provided by the email and enter it in the field above")
                .foregroundColor(.gray)
                .font(.caption)

            Button {
                UIApplication.endEditing()
                isManuallySOCPresented = false
                Task { await redeem(token) }
            } label: {
                Text("Continue")
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity)
                    .foregroundColor(.white)
                    .background(.logo)
                    .cornerRadius(12)
            }
        }
    }

    // MARK: - Functions
    private func handleScan(_ result: Result<ScanResult, ScanError>) {
        switch result {
        case .success(let result):
            isCameraSOCPresented = false
            Task { await redeem(SignInLink.token(fromQRCode: result.string)) }
        case .failure(.permissionDenied):
            isCameraDenied = true  // The card stays open and explains how to allow the camera
        case .failure(let error):
            logger.error("Scanning failed: \(error.localizedDescription)")
            isCameraSOCPresented = false
            isInvalidTokenAlertPresented = true
        }
    }

    private func redeem(pictureOf item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = CIImage(data: data),
              let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil),
              let content = (detector.features(in: image).first as? CIQRCodeFeature)?.messageString
        else {
            isNoQRCodeAlertPresented = true
            return
        }
        await redeem(SignInLink.token(fromQRCode: content))
    }

    private func redeem(_ token: String) async {
        isRedeeming = true
        defer { isRedeeming = false }
        do {
            isInvalidTokenAlertPresented = !(try await event.redeem(token: token))
        } catch {
            switch LoadFailure(error) {
            case .forbidden: isHttp403AlertPresented = true
            case .unknown: isInvalidTokenAlertPresented = true
            }
        }
    }
}

private struct RedeemOptionLabel: View {
    let title: LocalizedStringKey
    let systemImage: String
    let color: Color

    var body: some View {
        Label {
            HStack {
                Text(title)
                    .foregroundStyle(Color.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.gray.opacity(0.55))
                    .padding(.trailing, 1.5)
            }
        } icon: {
            ZStack {
                background
                    .foregroundStyle(color)
                    .font(.system(size: 28))
                Image(systemName: systemImage)
                    .foregroundStyle(.white)
                    .font(.system(size: 13))
            }
        }
    }

    @ViewBuilder
    private var background: some View {
        if #available(iOS 26, *) {
            Image(systemName: "app.fill").symbolColorRenderingMode(.gradient)
        } else {
            Image(systemName: "app.fill")
        }
    }
}

#if DEBUG
struct RedeemTokenView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack {
            RedeemTokenView()
                .environmentObject(OPassStore.mock().event!)
                .navigationTitle("Ticket")
        }
    }
}
#endif

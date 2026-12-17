//
//  TicketView.swift
//  OPass
//
//  Created by 張智堯 on 2022/4/1.
//  2025 OPass.
//

import SwiftUI
import PassKit
import QRCode

struct TicketView: View {

    @EnvironmentObject private var event: EventStore
    @State private var isTokenVisible = false
    @State private var isTokenCopied = false
    @State private var isSignOutAlertPresented = false
    @State private var walletPass: PKPass?
    @State private var defaultBrightness = UIScreen.main.brightness
    @AppStorage("AutoAdjustTicketBirghtness") private var autoAdjustBrightness = true  // Key kept misspelled to preserve the setting
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack {
            if let token = event.token {
                Form {
                    Section { qrCode(of: token) }
                        .listRowBackground(Color.clear)

                    Section {
                        tokenRow(token)
                    } header: {
                        Text("Token")
                    } footer: {
                        Text("Please keep your ticket as a secret. Do not share it with anyone else but the staff or event booths.")
                    }

                    if let walletPass {
                        AddPassToWalletButton([walletPass]) { _ in }
                            .addPassToWalletButtonStyle(.black)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets())
                    }

                    Section {
                        Toggle("Auto-Brighten", isOn: $autoAdjustBrightness)
                            .onChange(of: autoAdjustBrightness) {
                                if autoAdjustBrightness {
                                    self.defaultBrightness = UIScreen.main.brightness
                                    UIScreen.main.brightness = 1
                                } else { UIScreen.main.brightness = defaultBrightness }
                            }
                    }
                }
                .contentMargins(.top, 10)
                .onAppear { raiseBrightness() }
                .onDisappear { resetBrightness() }
                .onChange(of: scenePhase) {
                    if scenePhase == .active {
                        raiseBrightness()
                    } else {
                        resetBrightness()
                    }
                }
                .task { try? await event.loadAttendee() }
                .task { walletPass = await event.loadWalletPass() }
                .toolbar {
                    if let displayText = event.config.feature(.ticket)?.title {
                        ToolbarItem(placement: .principal) {
                            Text(displayText.localized()).font(.headline)
                        }
                    }

                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button { isSignOutAlertPresented = true } label: {
                            Text("Sign Out").foregroundColor(.red)
                        }
                    }
                }
            } else {
                RedeemTokenView()
                    .navigationTitle(event.config.feature(.ticket)?.title.localized() ?? "Ticket")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .alert("Are you sure you want to sign out?", isPresented: $isSignOutAlertPresented) {
            Button("Sign Out", role: .destructive) {
                event.signOut()
            }
            Button("Cancel", role: .cancel) { }
        }
        .trackScreen("TicketView")
    }

    private func qrCode(of token: String) -> some View {
        QRCodeViewUI(
            content: token,
            errorCorrection: .low,
            onPixelShape: QRCode.PixelShape.RoundedPath(
                cornerRadiusFraction: 1,
                hasInnerCorners: true
            ),
            eyeShape: QRCode.EyeShape.RoundedRect(cornerRadiusFraction: 0.6),
            logoTemplate: nil
        )
        .frame(
            width: UIScreen.main.bounds.width * 0.55,
            height: UIScreen.main.bounds.width * 0.55
        )
        .padding(UIScreen.main.bounds.width * 0.07)
        .background(Color.white)
        .cornerRadius(UIScreen.main.bounds.width * 0.1)
        .frame(maxWidth: .infinity)
    }

    private func tokenRow(_ token: String) -> some View {
        HStack(spacing: 20) {
            Group {
                if isTokenVisible {
                    Text(token)
                } else {
                    Text(String(repeating: "•", count: token.count))
                        .font(.title3)
                        .accessibilityLabel(Text("Token"))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .onTapGesture { isTokenVisible.toggle() }

            SFButton(isTokenVisible ? "Hide Token" : "Show Token", systemName: isTokenVisible ? "eye.slash" : "eye") {
                isTokenVisible.toggle()
            }

            SFButton("Copy Token", systemName: isTokenCopied ? "checkmark" : "square.on.square") {
                UIPasteboard.general.string = token
                isTokenCopied = true
            }
        }
        .buttonStyle(.borderless)
    }

    private func raiseBrightness() {
        if autoAdjustBrightness {
            UIScreen.main.brightness = 1
        }
    }
    private func resetBrightness() {
        if autoAdjustBrightness {
            UIScreen.main.brightness = defaultBrightness
        }
    }
}

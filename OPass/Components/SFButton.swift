//
//  SFButton.swift
//  OPass
//
//  Created by secminhr on 2022/3/24.
//  2025 OPass.
//

import SwiftUI

/// A button that shows only a symbol, with a title for VoiceOver.
struct SFButton: View {
    let title: LocalizedStringKey
    let systemName: String
    let action: () -> Void

    init(_ title: LocalizedStringKey, systemName: String, action: @escaping () -> Void) {
        self.title = title
        self.systemName = systemName
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .accessibilityLabel(Text(title))
        }
    }
}

#if DEBUG
struct SFButton_Previews: PreviewProvider {
    static var previews: some View {
        SFButton("Settings", systemName: "gearshape") {}
    }
}
#endif

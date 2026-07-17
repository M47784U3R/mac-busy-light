import SwiftUI

struct AboutView: View {
    @ObservedObject var localization = LocalizationManager.shared

    var body: some View {
        VStack(spacing: 12) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            Text("Busy Light")
                .font(.title2)
                .bold()
            Text(L("about.copyright"))
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("about.copyright")
        }
        .padding(32)
        .frame(width: 320, height: 240)
    }
}

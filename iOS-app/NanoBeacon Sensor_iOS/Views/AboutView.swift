import SwiftUI

struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(AppInfo.appName)
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundColor(AppStyle.primaryText)

                        Text("Companion app for InPlay IN120 BLE advertising-only temperature sensors. Scans nearby sensors and displays live temperature data from broadcast packets.")
                            .font(.subheadline)
                            .foregroundColor(AppStyle.secondaryText)
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Requires compatible InPlay IN120 temperature sensor hardware to display live readings.")
                            .font(.subheadline)
                            .foregroundColor(AppStyle.secondaryText)
                    }
                }

                SectionHeader(title: "How It Works")
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("• Scanning = scanning BLE advertisements")
                        Text("• Connected = matched device detected and receiving broadcasts (no BLE pairing)")
                    }
                    .font(.subheadline)
                    .foregroundColor(AppStyle.secondaryText)
                }

                SectionHeader(title: "Version")
                Card {
                    Text(AppInfo.versionBuildDisplay)
                        .font(.subheadline)
                        .foregroundColor(AppStyle.secondaryText)
                }

                SectionHeader(title: "Legal & Support")
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Link("Support", destination: AppInfo.supportURL)
                        Link("Terms of Use", destination: AppInfo.termsURL)
                        Link("Security Policy", destination: AppInfo.securityURL)
                        Link("Privacy Policy", destination: AppInfo.privacyPolicyURL)
                    }
                    .font(.subheadline)
                }

                Text(AppInfo.copyrightText)
                    .font(.footnote)
                    .foregroundColor(AppStyle.secondaryText)
                    .padding(.top, 4)
            }
            .padding(.horizontal)
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AboutView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            if #available(iOS 16.0, *) {
                NavigationStack {
                    AboutView()
                }
                .preferredColorScheme(.light)

                NavigationStack {
                    AboutView()
                }
                .preferredColorScheme(.dark)
            } else {
                NavigationView {
                    AboutView()
                }
                .preferredColorScheme(.light)

                NavigationView {
                    AboutView()
                }
                .preferredColorScheme(.dark)
            }
        }
    }
}

import SwiftUI

/// Gates `content` behind Face ID / passcode. `isUnlocked` is owned by the
/// caller so it can be reset to `false` when the app backgrounds.
struct AppLockGateView<Content: View>: View {
    let appLockService: AppLockService
    @Binding var isUnlocked: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        Group {
            if isUnlocked {
                content()
            } else {
                VStack(spacing: DesignTokens.Spacing.md) {
                    Image(systemName: "lock.fill")
                        .font(.largeTitle)
                    Text("Mone is locked")
                    Button("Unlock") {
                        Task { await unlock() }
                    }
                }
                .task { await unlock() }
            }
        }
    }

    private func unlock() async {
        isUnlocked = await appLockService.authenticate(reason: "Unlock Mone")
    }
}

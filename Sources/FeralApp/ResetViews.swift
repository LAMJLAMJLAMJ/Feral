#if canImport(SwiftUI) && os(macOS)
import FeralScene
import SwiftUI

/// File > Reset Everything…: asks first (ResetConfirmation), then empties the show.
struct ResetEverythingButton: View {
    @ObservedObject var model: EngineModel

    var body: some View {
        Button("Reset Everything…") { model.confirmingReset = true }
            .disabled(model.state == nil)
    }
}

/// Asks before resetting: everything, or everything but the speakers and output groups.
struct ResetConfirmation: ViewModifier {
    @ObservedObject var model: EngineModel
    @Binding var selection: Selection?
    @Binding var multiple: Set<Selection>

    func body(content: Content) -> some View {
        content.confirmationDialog("Reset everything?", isPresented: $model.confirmingReset, titleVisibility: .visible) {
            Button("Reset everything", role: .destructive) { reset(keepSpeakers: false) }
            Button("Reset, but keep the speakers and output groups") { reset(keepSpeakers: true) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every source, source group, snapshot, cue, room, motion clip, control mapping and the calibration go, "
                 + "and the Master and Reverb faders go back to 0 dB. Fades and clips stop. The show keeps its name. "
                 + "The sound card and the patch (engine.json) stay as they are. "
                 + "This can't be undone.")
        }
    }

    private func reset(keepSpeakers: Bool) {
        selection = nil
        multiple = []
        model.apply(.resetShow(keepSpeakers: keepSpeakers))
    }
}
#endif

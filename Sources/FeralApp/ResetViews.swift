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

/// Asks before resetting: everything, or everything but the speakers and output groups. Both clear
/// the patch and keep the sound card (L's choice).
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
                 + "The patch is cleared too (every input, output and Binaural L/R unpatched); the sound card stays. "
                 + "This can't be undone.")
        }
    }

    private func reset(keepSpeakers: Bool) {
        selection = nil
        multiple = []
        model.apply(.resetShow(keepSpeakers: keepSpeakers))
        // An empty patch leaves every input and output unpatched (engine.json's inputPatch and outputPatch).
        model.setPatch(inputs: [], outputs: [], monitor: [0, 0])
    }
}
#endif

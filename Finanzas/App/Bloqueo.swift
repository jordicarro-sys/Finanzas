import SwiftUI
import LocalAuthentication

final class Bloqueo: ObservableObject {
    @Published var desbloqueado = false
    private var autenticando = false

    func autenticar() {
        guard !autenticando else { return }
        let ctx = LAContext()
        ctx.localizedCancelTitle = "Cancelar"
        var error: NSError?
        // deviceOwnerAuthentication = Face ID y, si falla, código del iPhone
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            desbloqueado = true
            return
        }
        autenticando = true
        ctx.evaluatePolicy(.deviceOwnerAuthentication,
                           localizedReason: "Desbloquear Finanzas") { ok, _ in
            DispatchQueue.main.async {
                self.autenticando = false
                if ok { self.desbloqueado = true }
            }
        }
    }
}

struct PantallaBloqueo: View {
    let accion: () -> Void

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 24) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.green)
                Text("Finanzas")
                    .font(.largeTitle.bold())
                Button {
                    accion()
                } label: {
                    Label("Desbloquear", systemImage: "faceid")
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
        }
    }
}

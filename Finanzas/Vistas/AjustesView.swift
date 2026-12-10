import SwiftUI
import SwiftData

struct AjustesView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var configs: [Config]

    let saldoCalculado: Double
    @State private var saldoReal = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FilaImporte(titulo: "Saldo según la app", importe: saldoCalculado)
                    CampoImporte(titulo: "Saldo real", texto: $saldoReal)
                    Button("Ajustar saldo") { ajustar() }
                        .disabled(Num.parse(saldoReal) == nil)
                } header: {
                    Text("Cuenta principal")
                } footer: {
                    Text("Pon lo que marca tu banco ahora mismo y la app corregirá la diferencia. Hazlo la primera vez para fijar el saldo de partida.")
                }

                Section("Acerca de") {
                    HStack {
                        Text("Finanzas JCB")
                        Spacer()
                        Text("v1.0").foregroundStyle(.secondary)
                    }
                    Text("Todos los datos se guardan solo en este iPhone.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
        }
    }

    private func ajustar() {
        guard let real = Num.parse(saldoReal) else { return }
        let config: Config
        if let c = configs.first {
            config = c
        } else {
            config = Config()
            context.insert(config)
        }
        config.saldoInicial += real - saldoCalculado
        try? context.save()
        dismiss()
    }
}

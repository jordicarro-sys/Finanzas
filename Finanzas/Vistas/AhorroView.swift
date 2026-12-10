import SwiftUI
import SwiftData

struct AhorroView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \CuentaAhorro.orden) private var cuentas: [CuentaAhorro]
    @Query private var movimientos: [MovimientoAhorro]

    @State private var nuevaCuenta = false
    @State private var nombreCuenta = ""

    private var total: Double { cuentas.reduce(0) { $0 + $1.saldo } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    FilaImporte(titulo: "Total ahorrado", importe: total, color: .blue, icono: "banknote.fill")
                        .bold()
                }
                Section {
                    ForEach(cuentas) { c in
                        NavigationLink {
                            CuentaAhorroDetalle(cuenta: c)
                        } label: {
                            FilaImporte(titulo: c.nombre,
                                        subtitulo: "\(c.movimientos.count) movimientos",
                                        importe: c.saldo)
                        }
                    }
                    .onDelete { idx in
                        for i in idx { context.delete(cuentas[i]) }
                        try? context.save()
                    }
                } header: {
                    Text("Cuentas")
                } footer: {
                    Text("Entra en una cuenta para añadir aportaciones o retiradas.")
                }
            }
            .navigationTitle("Ahorro")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { nuevaCuenta = true } label: { Image(systemName: "plus") }
                }
            }
            .alert("Nueva cuenta de ahorro", isPresented: $nuevaCuenta) {
                TextField("Nombre", text: $nombreCuenta)
                Button("Crear") {
                    let n = nombreCuenta.trimmingCharacters(in: .whitespaces)
                    if !n.isEmpty {
                        let orden = (cuentas.map { $0.orden }.max() ?? 0) + 1
                        context.insert(CuentaAhorro(nombre: n, orden: orden))
                        try? context.save()
                    }
                    nombreCuenta = ""
                }
                Button("Cancelar", role: .cancel) { nombreCuenta = "" }
            }
        }
    }
}

struct CuentaAhorroDetalle: View {
    @Environment(\.modelContext) private var context
    let cuenta: CuentaAhorro
    @Query private var movimientosTodos: [MovimientoAhorro]
    @State private var nuevoMov = false

    private var ordenados: [MovimientoAhorro] {
        cuenta.movimientos.sorted { $0.fecha > $1.fecha }
    }

    var body: some View {
        List {
            Section {
                FilaImporte(titulo: "Saldo", importe: cuenta.saldo, color: .blue).bold()
            }
            Section("Movimientos") {
                if ordenados.isEmpty {
                    Text("Sin movimientos. Pulsa + para añadir.").foregroundStyle(.secondary)
                }
                ForEach(ordenados) { m in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.importe >= 0 ? "Aportación" : "Retirada")
                            Text([m.fecha.formatted(date: .abbreviated, time: .omitted), m.nota]
                                    .filter { !$0.isEmpty }
                                    .joined(separator: " · "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if !m.desdePrincipal {
                                Text("No afecta a la cuenta principal")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Text(m.importe.euros)
                            .monospacedDigit()
                            .foregroundStyle(m.importe >= 0 ? Color.green : Color.red)
                    }
                }
                .onDelete { idx in
                    let lista = ordenados
                    for i in idx { context.delete(lista[i]) }
                    try? context.save()
                }
            }
        }
        .navigationTitle(cuenta.nombre)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { nuevoMov = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $nuevoMov) { MovimientoAhorroForm(cuenta: cuenta) }
    }
}

struct MovimientoAhorroForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let cuenta: CuentaAhorro
    @State private var esAporte = true
    @State private var importe = ""
    @State private var fecha = Date.now
    @State private var nota = ""
    @State private var desdePrincipal = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Tipo", selection: $esAporte) {
                        Text("Aportación").tag(true)
                        Text("Retirada").tag(false)
                    }
                    .pickerStyle(.segmented)
                    CampoImporte(texto: $importe)
                    DatePicker("Fecha", selection: $fecha, displayedComponents: .date)
                    TextField("Nota (opcional)", text: $nota)
                }
                Section {
                    Toggle(esAporte ? "Sale de la cuenta principal" : "Vuelve a la cuenta principal",
                           isOn: $desdePrincipal)
                } footer: {
                    Text("Desactívalo para meter el saldo que ya tenías ahorrado antes de usar la app.")
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(cuenta.nombre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }.disabled(Num.parse(importe) == nil)
                }
            }
        }
    }

    private func guardar() {
        guard let v = Num.parse(importe) else { return }
        let m = MovimientoAhorro(fecha: fecha, importe: esAporte ? abs(v) : -abs(v),
                                 nota: nota, desdePrincipal: desdePrincipal)
        context.insert(m)
        m.cuenta = cuenta
        try? context.save()
        dismiss()
    }
}

import SwiftUI
import SwiftData

struct AhorroView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \CuentaAhorro.orden) private var cuentas: [CuentaAhorro]
    @Query private var movimientos: [MovimientoAhorro]

    @State private var nuevaCuenta = false
    @State private var borrar: BorradoPendiente?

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
                                        subtitulo: c.nota.isEmpty ? "\(c.movimientos.count) movimientos" : c.nota,
                                        importe: c.saldo)
                        }
                    }
                    .onDelete { idx in
                        borrar = BorradoPendiente(
                            items: idx.map { cuentas[$0] },
                            mensaje: "Se borrará la cuenta con todos sus movimientos. El dinero que salió de la cuenta principal volverá a contar en ella.")
                    }
                } header: {
                    Text("Cuentas")
                } footer: {
                    Text("Entra en una cuenta para añadir movimientos o editar su nombre y comentario.")
                }
            }
            .navigationTitle("Ahorro")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { nuevaCuenta = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $nuevaCuenta) { CuentaForm(cuenta: nil) }
            .confirmarBorrado($borrar, context: context)
        }
    }
}

struct CuentaAhorroDetalle: View {
    @Environment(\.modelContext) private var context
    let cuenta: CuentaAhorro
    @Query private var movimientosTodos: [MovimientoAhorro]

    @State private var nuevoMov = false
    @State private var editarCuenta = false
    @State private var editMov: MovimientoAhorro?
    @State private var borrar: BorradoPendiente?

    private var ordenados: [MovimientoAhorro] {
        cuenta.movimientos.sorted { $0.fecha > $1.fecha }
    }

    var body: some View {
        List {
            Section {
                FilaImporte(titulo: "Saldo", importe: cuenta.saldo, color: .blue).bold()
                if !cuenta.nota.isEmpty {
                    Label(cuenta.nota, systemImage: "text.bubble")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Section("Movimientos · toca para editar") {
                if ordenados.isEmpty {
                    Text("Sin movimientos. Pulsa + para añadir.").foregroundStyle(.secondary)
                }
                ForEach(ordenados) { m in
                    Button { editMov = m } label: {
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
                    .tint(Color.primary)
                }
                .onDelete { idx in
                    let lista = ordenados
                    borrar = BorradoPendiente(items: idx.map { lista[$0] },
                                              mensaje: "Se eliminará este movimiento.")
                }
            }
        }
        .navigationTitle(cuenta.nombre)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { editarCuenta = true } label: { Image(systemName: "pencil") }
                Button { nuevoMov = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $nuevoMov) { MovimientoAhorroForm(cuenta: cuenta, movimiento: nil) }
        .sheet(item: $editMov) { m in MovimientoAhorroForm(cuenta: cuenta, movimiento: m) }
        .sheet(isPresented: $editarCuenta) { CuentaForm(cuenta: cuenta) }
        .confirmarBorrado($borrar, context: context)
    }
}

struct CuentaForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CuentaAhorro.orden) private var cuentas: [CuentaAhorro]

    let cuenta: CuentaAhorro?
    @State private var nombre: String
    @State private var nota: String

    init(cuenta: CuentaAhorro?) {
        self.cuenta = cuenta
        _nombre = State(initialValue: cuenta?.nombre ?? "")
        _nota = State(initialValue: cuenta?.nota ?? "")
    }

    private var nombreLimpio: String { nombre.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nombre", text: $nombre)
                }
                Section {
                    TextField("Comentario", text: $nota, axis: .vertical)
                        .lineLimit(2...6)
                } header: {
                    Text("Comentario")
                } footer: {
                    Text("Por ejemplo: en qué banco está, si es un depósito, a qué tipo, para qué es…")
                }
            }
            .navigationTitle(cuenta == nil ? "Nueva cuenta" : "Editar cuenta")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }.disabled(nombreLimpio.isEmpty)
                }
            }
        }
    }

    private func guardar() {
        let n = nota.trimmingCharacters(in: .whitespacesAndNewlines)
        if let c = cuenta {
            c.nombre = nombreLimpio
            c.nota = n
        } else {
            let orden = (cuentas.map { $0.orden }.max() ?? 0) + 1
            context.insert(CuentaAhorro(nombre: nombreLimpio, orden: orden, nota: n))
        }
        try? context.save()
        dismiss()
    }
}

struct MovimientoAhorroForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let cuenta: CuentaAhorro
    let movimiento: MovimientoAhorro?
    @State private var esAporte: Bool
    @State private var importe: String
    @State private var fecha: Date
    @State private var nota: String
    @State private var desdePrincipal: Bool

    init(cuenta: CuentaAhorro, movimiento: MovimientoAhorro?) {
        self.cuenta = cuenta
        self.movimiento = movimiento
        _esAporte = State(initialValue: (movimiento?.importe ?? 1) >= 0)
        _importe = State(initialValue: movimiento.map { Num.texto(abs($0.importe)) } ?? "")
        _fecha = State(initialValue: movimiento?.fecha ?? .now)
        _nota = State(initialValue: movimiento?.nota ?? "")
        _desdePrincipal = State(initialValue: movimiento?.desdePrincipal ?? true)
    }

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
            .navigationTitle(movimiento == nil ? cuenta.nombre : "Editar movimiento")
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
        let firmado = esAporte ? abs(v) : -abs(v)
        if let m = movimiento {
            m.importe = firmado
            m.fecha = fecha
            m.nota = nota
            m.desdePrincipal = desdePrincipal
        } else {
            let m = MovimientoAhorro(fecha: fecha, importe: firmado, nota: nota, desdePrincipal: desdePrincipal)
            context.insert(m)
            m.cuenta = cuenta
        }
        try? context.save()
        dismiss()
    }
}

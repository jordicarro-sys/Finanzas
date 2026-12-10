import SwiftUI
import SwiftData

struct InversionesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Activo.nombre) private var activos: [Activo]
    @Query private var operaciones: [Operacion]

    @State private var nuevaOp = false

    private var invertido: Double { activos.reduce(0) { $0 + $1.invertido } }
    private var valor: Double { activos.reduce(0) { $0 + $1.valorActual } }
    private var ganancia: Double { valor - invertido }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    FilaImporte(titulo: "Invertido", importe: invertido)
                    FilaImporte(titulo: "Valor actual", importe: valor, color: .purple).bold()
                    FilaImporte(titulo: "Ganancia / pérdida",
                                subtitulo: invertido > 0
                                    ? (ganancia / invertido).formatted(.percent.precision(.fractionLength(2)))
                                    : nil,
                                importe: ganancia,
                                color: ganancia >= 0 ? .green : .red)
                }

                if activos.isEmpty {
                    Section {
                        Text("Pulsa + para registrar tu primera compra de acciones, ETF o cripto.")
                            .foregroundStyle(.secondary)
                    }
                }

                ForEach(TipoActivo.allCases) { tipo in
                    let lista = activos.filter { $0.tipoEnum == tipo }
                    if !lista.isEmpty {
                        Section(tipo.rawValue) {
                            ForEach(lista) { a in
                                NavigationLink {
                                    ActivoDetalle(activo: a)
                                } label: {
                                    FilaActivo(activo: a)
                                }
                            }
                            .onDelete { idx in
                                for i in idx { context.delete(lista[i]) }
                                try? context.save()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Inversiones")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { nuevaOp = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $nuevaOp) { OperacionForm(activoFijo: nil) }
        }
    }
}

struct FilaActivo: View {
    let activo: Activo

    var body: some View {
        HStack {
            Image(systemName: activo.tipoEnum.icono)
                .foregroundStyle(.purple)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(activo.nombre)
                Text("\(Num.texto(activo.cantidad))\(activo.ticker.isEmpty ? "" : " " + activo.ticker)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(activo.valorActual.euros).monospacedDigit()
                Text(activo.gananciaPct.formatted(.percent.precision(.fractionLength(1))))
                    .font(.caption)
                    .foregroundStyle(activo.ganancia >= 0 ? Color.green : Color.red)
            }
        }
    }
}

struct ActivoDetalle: View {
    @Environment(\.modelContext) private var context
    let activo: Activo
    @Query private var operacionesTodas: [Operacion]

    @State private var nuevaOp = false
    @State private var editarPrecio = false
    @State private var precioTexto = ""

    private var ops: [Operacion] { activo.operaciones.sorted { $0.fecha > $1.fecha } }

    var body: some View {
        List {
            Section("Posición") {
                HStack {
                    Text("Cantidad")
                    Spacer()
                    Text(Num.texto(activo.cantidad)).monospacedDigit()
                }
                FilaImporte(titulo: "Coste medio", importe: activo.costeMedio)
                FilaImporte(titulo: "Invertido", importe: activo.invertido)
                Button {
                    precioTexto = Num.texto(activo.precioActual)
                    editarPrecio = true
                } label: {
                    FilaImporte(titulo: "Precio actual",
                                subtitulo: "Toca para actualizar · "
                                    + activo.precioActualizado.formatted(date: .abbreviated, time: .omitted),
                                importe: activo.precioActual,
                                color: .accentColor)
                }
                .tint(Color.primary)
                FilaImporte(titulo: "Valor actual", importe: activo.valorActual).bold()
                FilaImporte(titulo: "Ganancia / pérdida",
                            subtitulo: activo.gananciaPct.formatted(.percent.precision(.fractionLength(2))),
                            importe: activo.ganancia,
                            color: activo.ganancia >= 0 ? .green : .red)
            }

            Section("Operaciones") {
                ForEach(ops) { op in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(op.esCompra ? "Compra" : "Venta")
                                .foregroundStyle(op.esCompra ? Color.green : Color.red)
                            Text("\(Num.texto(op.cantidad)) × \(op.precio.euros)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(op.total.euros).monospacedDigit()
                            Text(op.fecha.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { idx in
                    let lista = ops
                    for i in idx { context.delete(lista[i]) }
                    try? context.save()
                }
            }
        }
        .navigationTitle(activo.nombre)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { nuevaOp = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $nuevaOp) { OperacionForm(activoFijo: activo) }
        .alert("Precio actual", isPresented: $editarPrecio) {
            TextField("Precio", text: $precioTexto)
                .keyboardType(.decimalPad)
            Button("Guardar") {
                if let v = Num.parse(precioTexto) {
                    activo.precioActual = v
                    activo.precioActualizado = .now
                    try? context.save()
                }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Precio por unidad en euros")
        }
    }
}

struct OperacionForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Activo.nombre) private var activos: [Activo]

    let activoFijo: Activo?

    @State private var seleccion: PersistentIdentifier? = nil
    @State private var nombre = ""
    @State private var ticker = ""
    @State private var tipo: TipoActivo = .etf
    @State private var esCompra = true
    @State private var cantidad = ""
    @State private var precio = ""
    @State private var comision = ""
    @State private var fecha = Date.now
    @State private var desdePrincipal = true

    private var activoElegido: Activo? {
        if let activoFijo { return activoFijo }
        guard let seleccion else { return nil }
        return activos.first { $0.persistentModelID == seleccion }
    }

    private var total: Double {
        let c = Num.parse(cantidad) ?? 0
        let p = Num.parse(precio) ?? 0
        let com = Num.parse(comision) ?? 0
        return c * p + (esCompra ? com : -com)
    }

    private var valido: Bool {
        guard let c = Num.parse(cantidad), c > 0, Num.parse(precio) != nil else { return false }
        return activoElegido != nil || !nombre.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                if activoFijo == nil {
                    Section("Activo") {
                        Picker("Activo", selection: $seleccion) {
                            Text("Nuevo activo…").tag(PersistentIdentifier?.none)
                            ForEach(activos) { a in
                                Text(a.nombre).tag(PersistentIdentifier?.some(a.persistentModelID))
                            }
                        }
                        if seleccion == nil {
                            TextField("Nombre (ej. Vanguard S&P 500)", text: $nombre)
                            TextField("Ticker (opcional)", text: $ticker)
                                .textInputAutocapitalization(.characters)
                            Picker("Tipo", selection: $tipo) {
                                ForEach(TipoActivo.allCases) { t in Text(t.rawValue).tag(t) }
                            }
                        }
                    }
                }

                Section("Operación") {
                    Picker("Operación", selection: $esCompra) {
                        Text("Compra").tag(true)
                        Text("Venta").tag(false)
                    }
                    .pickerStyle(.segmented)
                    CampoImporte(titulo: "Cantidad", texto: $cantidad, sufijo: "")
                    CampoImporte(titulo: "Precio unidad", texto: $precio)
                    CampoImporte(titulo: "Comisión", texto: $comision)
                    DatePicker("Fecha", selection: $fecha, displayedComponents: .date)
                    FilaImporte(titulo: "Total", importe: total).bold()
                }

                Section {
                    Toggle(esCompra ? "Pagar desde cuenta principal" : "Cobrar en cuenta principal",
                           isOn: $desdePrincipal)
                } footer: {
                    Text("Desactívalo para registrar compras antiguas o hechas con dinero que no está en la cuenta principal.")
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(activoFijo?.nombre ?? "Nueva operación")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }.disabled(!valido)
                }
            }
        }
    }

    private func guardar() {
        guard valido, let c = Num.parse(cantidad), let p = Num.parse(precio) else { return }
        let a: Activo
        if let existente = activoElegido {
            a = existente
        } else {
            a = Activo(nombre: nombre.trimmingCharacters(in: .whitespaces),
                       ticker: ticker.uppercased(), tipo: tipo, precioActual: p)
            context.insert(a)
        }
        let op = Operacion(fecha: fecha, esCompra: esCompra, cantidad: c, precio: p,
                           comision: Num.parse(comision) ?? 0, desdePrincipal: desdePrincipal)
        context.insert(op)
        op.activo = a
        if a.precioActual == 0 || fecha >= a.precioActualizado {
            a.precioActual = p
            a.precioActualizado = fecha
        }
        try? context.save()
        dismiss()
    }
}

import SwiftUI
import SwiftData

struct InversionesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Activo.nombre) private var activos: [Activo]
    @Query private var operaciones: [Operacion]

    @State private var nuevaOp = false
    @State private var actualizando = false
    @State private var errores: Set<String> = []
    @State private var ultima: Date?
    @State private var borrar: BorradoPendiente?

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
                } footer: {
                    if let ultima {
                        Text(textoEstado(ultima))
                    }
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
                                    FilaActivo(activo: a, conError: errores.contains(a.nombre))
                                }
                            }
                            .onDelete { idx in
                                borrar = BorradoPendiente(
                                    items: idx.map { lista[$0] },
                                    mensaje: "Se borrará el activo con todas sus operaciones.")
                            }
                        }
                    }
                }
            }
            .refreshable { await actualizar() }
            .task {
                // Actualiza al entrar y cada minuto mientras estés en esta pestaña
                while !Task.isCancelled {
                    await actualizar()
                    try? await Task.sleep(for: .seconds(60))
                }
            }
            .navigationTitle("Inversiones")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if actualizando {
                        ProgressView()
                    } else {
                        Button {
                            Task { await actualizar() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { nuevaOp = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $nuevaOp) { OperacionForm(activoFijo: nil) }
            .confirmarBorrado($borrar, context: context)
        }
    }

    private func textoEstado(_ fecha: Date) -> String {
        var t = "Precios actualizados a las \(fecha.formatted(date: .omitted, time: .shortened))."
        if !errores.isEmpty {
            t += " Sin precio: " + errores.sorted().joined(separator: ", ") + ". Revisa el ticker."
        }
        return t
    }

    @MainActor
    private func actualizar() async {
        guard !actualizando, !activos.isEmpty else { return }
        actualizando = true
        errores = await ActualizadorPrecios.actualizar(activos)
        try? context.save()
        ultima = .now
        actualizando = false
    }
}

struct FilaActivo: View {
    let activo: Activo
    var conError: Bool = false

    var body: some View {
        HStack {
            Image(systemName: activo.tipoEnum.icono)
                .foregroundStyle(.purple)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(activo.nombre)
                    if conError {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                Text("Compra \(activo.costeMedio.euros) → ahora \(activo.precioActual.euros)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("\(Num.texto(activo.cantidad))\(activo.ticker.isEmpty ? "" : " " + activo.ticker)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(activo.valorActual.euros).monospacedDigit()
                Text(activo.gananciaPct.formatted(.percent.precision(.fractionLength(1))))
                    .font(.caption.bold())
                    .foregroundStyle(activo.ganancia >= 0 ? Color.green : Color.red)
                Text(activo.ganancia.euros)
                    .font(.caption2)
                    .monospacedDigit()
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
    @State private var editOp: Operacion?
    @State private var editarActivo = false
    @State private var editarPrecio = false
    @State private var precioTexto = ""
    @State private var error = false
    @State private var borrar: BorradoPendiente?

    private var ops: [Operacion] { activo.operaciones.sorted { $0.fecha > $1.fecha } }

    var body: some View {
        List {
            Section("Compra vs. ahora") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Precio medio compra").font(.caption).foregroundStyle(.secondary)
                        Text(activo.costeMedio.euros).font(.title3.bold()).monospacedDigit()
                    }
                    Spacer()
                    Image(systemName: "arrow.right").foregroundStyle(.secondary)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Precio actual").font(.caption).foregroundStyle(.secondary)
                        Text(activo.precioActual.euros)
                            .font(.title3.bold())
                            .monospacedDigit()
                            .foregroundStyle(activo.precioActual >= activo.costeMedio ? Color.green : Color.red)
                    }
                }
                .padding(.vertical, 4)
                FilaImporte(titulo: "Diferencia por unidad",
                            importe: activo.precioActual - activo.costeMedio,
                            color: activo.precioActual >= activo.costeMedio ? .green : .red)
                FilaImporte(titulo: "Ganancia / pérdida",
                            subtitulo: activo.gananciaPct.formatted(.percent.precision(.fractionLength(2))),
                            importe: activo.ganancia,
                            color: activo.ganancia >= 0 ? .green : .red)
                    .bold()
                if error {
                    Label("No se pudo obtener el precio. Revisa el ticker.", systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            Section("Posición") {
                HStack {
                    Text("Cantidad")
                    Spacer()
                    Text(Num.texto(activo.cantidad)).monospacedDigit()
                }
                FilaImporte(titulo: "Invertido", importe: activo.invertido)
                FilaImporte(titulo: "Valor actual", importe: activo.valorActual)
                Button {
                    precioTexto = Num.texto(activo.precioActual)
                    editarPrecio = true
                } label: {
                    FilaImporte(titulo: activo.precioAuto ? "Precio (automático)" : "Precio (manual)",
                                subtitulo: "Actualizado "
                                    + activo.precioActualizado.formatted(date: .abbreviated, time: .shortened)
                                    + " · toca para cambiarlo a mano",
                                importe: activo.precioActual,
                                color: .accentColor)
                }
                .tint(Color.primary)
            }

            Section("Operaciones · toca para editar") {
                ForEach(ops) { op in
                    Button { editOp = op } label: {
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
                    .tint(Color.primary)
                }
                .onDelete { idx in
                    let lista = ops
                    borrar = BorradoPendiente(items: idx.map { lista[$0] },
                                              mensaje: "Se eliminará esta operación.")
                }
            }
        }
        .refreshable { await actualizar() }
        .task { await actualizar() }
        .navigationTitle(activo.nombre)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { editarActivo = true } label: { Image(systemName: "pencil") }
                Button { nuevaOp = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $nuevaOp) { OperacionForm(activoFijo: activo) }
        .sheet(item: $editOp) { op in OperacionForm(activoFijo: activo, operacion: op) }
        .sheet(isPresented: $editarActivo) { ActivoForm(activo: activo) }
        .confirmarBorrado($borrar, context: context)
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
            Text(activo.precioAuto
                 ? "Precio por unidad en euros. Se volverá a actualizar solo; desactiva el precio automático en Editar si quieres fijarlo."
                 : "Precio por unidad en euros")
        }
    }

    @MainActor
    private func actualizar() async {
        guard activo.precioAuto else { return }
        let errores = await ActualizadorPrecios.actualizar([activo])
        error = !errores.isEmpty
        try? context.save()
    }
}

// MARK: - Editar activo

struct ActivoForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let activo: Activo
    @State private var nombre: String
    @State private var ticker: String
    @State private var tipo: TipoActivo
    @State private var precioAuto: Bool

    init(activo: Activo) {
        self.activo = activo
        _nombre = State(initialValue: activo.nombre)
        _ticker = State(initialValue: activo.ticker)
        _tipo = State(initialValue: activo.tipoEnum)
        _precioAuto = State(initialValue: activo.precioAuto)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nombre", text: $nombre)
                    TextField("Ticker", text: $ticker)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    Picker("Tipo", selection: $tipo) {
                        ForEach(TipoActivo.allCases) { t in Text(t.rawValue).tag(t) }
                    }
                    Toggle("Precio automático", isOn: $precioAuto)
                } footer: {
                    Text(AyudaTicker.texto)
                }
            }
            .navigationTitle("Editar activo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }
                        .disabled(nombre.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func guardar() {
        let t = ticker.trimmingCharacters(in: .whitespaces).uppercased()
        if t != activo.ticker || tipo.rawValue != activo.tipo {
            activo.idCripto = ""
        }
        activo.nombre = nombre.trimmingCharacters(in: .whitespaces)
        activo.ticker = t
        activo.tipo = tipo.rawValue
        activo.precioAuto = precioAuto
        try? context.save()
        dismiss()
    }
}

enum AyudaTicker {
    static let texto = "Ticker para el precio automático:\n• ETF y acciones: símbolo de Yahoo Finance con su bolsa, por ejemplo VWCE.DE, IWDA.AS, SAN.MC o AAPL.\n• Cripto: el símbolo, por ejemplo BTC, ETH o SOL.\nSi cotiza en otra moneda, se convierte a euros."
}

// MARK: - Nueva / editar operación

struct OperacionForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Activo.nombre) private var activos: [Activo]

    let activoFijo: Activo?
    let operacion: Operacion?

    @State private var seleccion: PersistentIdentifier? = nil
    @State private var nombre = ""
    @State private var ticker = ""
    @State private var tipo: TipoActivo = .etf
    @State private var esCompra: Bool
    @State private var cantidad: String
    @State private var precio: String
    @State private var comision: String
    @State private var fecha: Date
    @State private var desdePrincipal: Bool
    @State private var confirmarBorrar = false

    init(activoFijo: Activo?, operacion: Operacion? = nil) {
        self.activoFijo = activoFijo ?? operacion?.activo
        self.operacion = operacion
        _esCompra = State(initialValue: operacion?.esCompra ?? true)
        _cantidad = State(initialValue: operacion.map { Num.texto($0.cantidad) } ?? "")
        _precio = State(initialValue: operacion.map { Num.texto($0.precio) } ?? "")
        _comision = State(initialValue: operacion.map { $0.comision == 0 ? "" : Num.texto($0.comision) } ?? "")
        _fecha = State(initialValue: operacion?.fecha ?? .now)
        _desdePrincipal = State(initialValue: operacion?.desdePrincipal ?? true)
    }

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

    /// Cantidad que se puede vender (sin contar esta misma operación si se está editando)
    private var disponible: Double {
        guard let a = activoElegido else { return 0 }
        let otras = a.operaciones.filter { $0.persistentModelID != operacion?.persistentModelID }
        return Calculos.posicion(otras).cantidad
    }

    private var ventaExcesiva: Bool {
        guard !esCompra, let c = Num.parse(cantidad) else { return false }
        return c > disponible + 0.00000001
    }

    private var valido: Bool {
        guard let c = Num.parse(cantidad), c > 0, Num.parse(precio) != nil else { return false }
        if ventaExcesiva { return false }
        return activoElegido != nil || !nombre.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                if activoFijo == nil {
                    Section {
                        Picker("Activo", selection: $seleccion) {
                            Text("Nuevo activo…").tag(PersistentIdentifier?.none)
                            ForEach(activos) { a in
                                Text(a.nombre).tag(PersistentIdentifier?.some(a.persistentModelID))
                            }
                        }
                        if seleccion == nil {
                            TextField("Nombre (ej. Vanguard FTSE All-World)", text: $nombre)
                            TextField("Ticker (ej. VWCE.DE o BTC)", text: $ticker)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                            Picker("Tipo", selection: $tipo) {
                                ForEach(TipoActivo.allCases) { t in Text(t.rawValue).tag(t) }
                            }
                        }
                    } header: {
                        Text("Activo")
                    } footer: {
                        if seleccion == nil { Text(AyudaTicker.texto) }
                    }
                }

                Section("Operación") {
                    Picker("Operación", selection: $esCompra) {
                        Text("Compra").tag(true)
                        Text("Venta").tag(false)
                    }
                    .pickerStyle(.segmented)
                    CampoImporte(titulo: "Cantidad", texto: $cantidad, sufijo: "")
                    if !esCompra {
                        Text("Disponible: \(Num.texto(disponible))")
                            .font(.caption)
                            .foregroundStyle(ventaExcesiva ? Color.red : Color.secondary)
                    }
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

                if operacion != nil {
                    Section {
                        Button("Eliminar operación", role: .destructive) { confirmarBorrar = true }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(operacion != nil ? "Editar operación" : (activoFijo?.nombre ?? "Nueva operación"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }.disabled(!valido)
                }
            }
            .confirmationDialog("¿Eliminar esta operación?", isPresented: $confirmarBorrar,
                                titleVisibility: .visible) {
                Button("Eliminar", role: .destructive) {
                    if let op = operacion { context.delete(op) }
                    try? context.save()
                    dismiss()
                }
            }
        }
    }

    private func guardar() {
        guard valido, let c = Num.parse(cantidad), let p = Num.parse(precio) else { return }
        let com = Num.parse(comision) ?? 0

        if let op = operacion {
            op.esCompra = esCompra
            op.cantidad = c
            op.precio = p
            op.comision = com
            op.fecha = fecha
            op.desdePrincipal = desdePrincipal
            try? context.save()
            dismiss()
            return
        }

        let a: Activo
        if let existente = activoElegido {
            a = existente
        } else {
            a = Activo(nombre: nombre.trimmingCharacters(in: .whitespaces),
                       ticker: ticker.trimmingCharacters(in: .whitespaces).uppercased(),
                       tipo: tipo, precioActual: p)
            context.insert(a)
        }
        let op = Operacion(fecha: fecha, esCompra: esCompra, cantidad: c, precio: p,
                           comision: com, desdePrincipal: desdePrincipal)
        context.insert(op)
        op.activo = a
        if a.precioActual == 0 {
            a.precioActual = p
            a.precioActualizado = fecha
        }
        try? context.save()
        dismiss()
    }
}

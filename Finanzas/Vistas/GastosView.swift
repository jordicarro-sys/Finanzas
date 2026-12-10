import SwiftUI
import SwiftData

struct GastosView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \GastoFijo.diaCargo) private var fijos: [GastoFijo]
    @Query(sort: \GastoVariable.fecha, order: .reverse) private var variables: [GastoVariable]
    @Query private var pagos: [PagoFijo]
    @Query(sort: \Categoria.nombre) private var categorias: [Categoria]

    @State private var mes = Mes.inicio(.now)
    @State private var seccion = 0
    @State private var nuevoFijo = false
    @State private var editFijo: GastoFijo?
    @State private var nuevoVar = false
    @State private var editVar: GastoVariable?
    @State private var pagoEditando: PagoFijo?
    @State private var textoPago = ""
    @State private var borrar: BorradoPendiente?

    private var clave: String { Mes.clave(mes) }
    private var fijosActivos: [GastoFijo] { fijos.filter { $0.activo } }
    private var fijosInactivos: [GastoFijo] { fijos.filter { !$0.activo } }

    private func pago(de g: GastoFijo) -> PagoFijo? {
        pagos.first { $0.mes == clave && $0.gasto?.persistentModelID == g.persistentModelID }
    }

    private func categoria(_ nombre: String) -> Categoria? {
        categorias.first { $0.nombre == nombre }
    }

    var body: some View {
        NavigationStack {
            List {
                Section { SelectorMes(mes: $mes) }
                Section {
                    Picker("Tipo", selection: $seccion) {
                        Text("Fijos").tag(0)
                        Text("Variables").tag(1)
                    }
                    .pickerStyle(.segmented)
                }
                if seccion == 0 {
                    seccionFijos
                } else {
                    seccionVariables
                }
            }
            .navigationTitle("Gastos")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        BuscarView()
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        if seccion == 0 { nuevoFijo = true } else { nuevoVar = true }
                    } label: { Image(systemName: "plus") }
                }
            }
            .confirmarBorrado($borrar, context: context)
            .sheet(isPresented: $nuevoFijo) { GastoFijoForm(gasto: nil) }
            .sheet(item: $editFijo) { g in GastoFijoForm(gasto: g) }
            .sheet(isPresented: $nuevoVar) { GastoVariableForm(gasto: nil, mes: mes) }
            .sheet(item: $editVar) { g in GastoVariableForm(gasto: g, mes: mes) }
            .alert("Importe pagado",
                   isPresented: Binding(get: { pagoEditando != nil },
                                        set: { if !$0 { pagoEditando = nil } }),
                   presenting: pagoEditando) { p in
                TextField("Importe", text: $textoPago)
                    .keyboardType(.decimalPad)
                Button("Guardar") {
                    if let v = Num.parse(textoPago) {
                        p.importe = v
                        try? context.save()
                    }
                }
                Button("Cancelar", role: .cancel) {}
            } message: { _ in
                Text("Solo cambia lo pagado este mes, no el importe del gasto fijo.")
            }
        }
    }

    // MARK: Fijos

    @ViewBuilder
    private var seccionFijos: some View {
        let pagadoMes = pagos.filter { $0.mes == clave }.reduce(0) { $0 + $1.importe }
        let pendiente = fijosActivos.filter { pago(de: $0) == nil }.reduce(0) { $0 + $1.importe }

        Section {
            FilaImporte(titulo: "Pagado", importe: pagadoMes, color: .red)
            FilaImporte(titulo: "Pendiente", importe: pendiente, color: .orange)
        }

        Section {
            if fijosActivos.isEmpty {
                Text("Añade tus gastos fijos con el botón +").foregroundStyle(.secondary)
            }
            ForEach(fijosActivos) { g in
                let p = pago(de: g)
                HStack(spacing: 12) {
                    Image(systemName: p != nil ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(p != nil ? Color.green : Color.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(g.nombre)
                            .strikethrough(p != nil)
                        Text(p != nil ? "Pagado" : "Día \(g.diaCargo)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text((p?.importe ?? g.importe).euros)
                        .monospacedDigit()
                        .foregroundStyle(p != nil ? Color.secondary : Color.primary)
                }
                .contentShape(Rectangle())
                .onTapGesture { alternar(g) }
                .swipeActions(edge: .trailing) {
                    Button("Editar") { editFijo = g }.tint(.blue)
                    if let p {
                        Button("Importe") {
                            textoPago = Num.texto(p.importe)
                            pagoEditando = p
                        }
                        .tint(.orange)
                    }
                }
            }
        } header: {
            Text("Toca para marcar como pagado")
        } footer: {
            Text("Desliza a la izquierda para editar el gasto fijo o el importe pagado este mes.")
        }

        if !fijosInactivos.isEmpty {
            Section("Desactivados") {
                ForEach(fijosInactivos) { g in
                    Button { editFijo = g } label: {
                        FilaImporte(titulo: g.nombre, importe: g.importe, color: .secondary)
                    }
                    .tint(Color.primary)
                }
            }
        }
    }

    private func subtitulo(_ g: GastoVariable) -> String {
        var t = "\(g.categoria) · \(g.fecha.formatted(date: .abbreviated, time: .omitted))"
        if let e = g.evento { t += " · ✈︎ \(e.nombre)" }
        return t
    }

    private func alternar(_ g: GastoFijo) {
        if let p = pago(de: g) {
            context.delete(p)
        } else {
            let p = PagoFijo(mes: clave, concepto: g.nombre, importe: g.importe,
                             fechaPago: Mes.fechaPorDefecto(mes))
            context.insert(p)
            p.gasto = g
        }
        try? context.save()
    }

    // MARK: Variables

    @ViewBuilder
    private var seccionVariables: some View {
        let delMes = variables.filter { Mes.mismoMes($0.fecha, mes) }
        let total = delMes.reduce(0) { $0 + $1.importe }
        let porCategoria = Dictionary(grouping: delMes, by: { $0.categoria })
            .map { (categoria: $0.key, total: $0.value.reduce(0) { $0 + $1.importe }) }
            .sorted { $0.total > $1.total }

        Section {
            FilaImporte(titulo: "Total variables", importe: total, color: .red)
        }

        if !porCategoria.isEmpty {
            Section("Por categoría · toca para ver detalle") {
                ForEach(porCategoria, id: \.categoria) { c in
                    let cat = categoria(c.categoria)
                    let color = Paleta.color(cat?.color ?? "gris")
                    NavigationLink {
                        CategoriaDetalle(nombre: c.categoria)
                    } label: {
                        HStack(spacing: 12) {
                            IconoCirculo(icono: cat?.icono ?? "tag.fill", color: color)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(c.categoria)
                                    Spacer()
                                    Text(c.total.euros).monospacedDigit()
                                }
                                ProgressView(value: total > 0 ? c.total / total : 0)
                                    .tint(color)
                            }
                        }
                    }
                }
            }
        }

        Section {
            NavigationLink {
                CategoriasView()
            } label: {
                Label("Categorías: consultar y editar", systemImage: "square.grid.2x2")
            }
            NavigationLink {
                EventosView()
            } label: {
                Label("Viajes y eventos", systemImage: "airplane")
            }
        }

        Section("Movimientos") {
            if delMes.isEmpty {
                Text("Sin gastos variables este mes").foregroundStyle(.secondary)
            }
            ForEach(delMes) { g in
                let cat = categoria(g.categoria)
                Button { editVar = g } label: {
                    HStack(spacing: 12) {
                        IconoCirculo(icono: cat?.icono ?? "tag.fill",
                                     color: Paleta.color(cat?.color ?? "gris"))
                        FilaImporte(titulo: g.concepto.isEmpty ? g.categoria : g.concepto,
                                    subtitulo: subtitulo(g),
                                    importe: g.importe)
                    }
                }
                .tint(Color.primary)
            }
            .onDelete { idx in
                borrar = BorradoPendiente(items: idx.map { delMes[$0] },
                                          mensaje: "Se eliminará este gasto.")
            }
        }
    }
}

// MARK: - Formularios

struct GastoFijoForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let gasto: GastoFijo?
    @State private var nombre: String
    @State private var importe: String
    @State private var dia: Int
    @State private var activo: Bool
    @State private var confirmarBorrar = false

    init(gasto: GastoFijo?) {
        self.gasto = gasto
        _nombre = State(initialValue: gasto?.nombre ?? "")
        _importe = State(initialValue: gasto.map { Num.texto($0.importe) } ?? "")
        _dia = State(initialValue: gasto?.diaCargo ?? 1)
        _activo = State(initialValue: gasto?.activo ?? true)
    }

    private var valido: Bool {
        !nombre.trimmingCharacters(in: .whitespaces).isEmpty && Num.parse(importe) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nombre (ej. Alquiler, Luz, Netflix)", text: $nombre)
                    CampoImporte(texto: $importe)
                    Stepper("Día de cargo: \(dia)", value: $dia, in: 1...31)
                }
                if gasto != nil {
                    Section {
                        Toggle("Activo", isOn: $activo)
                    } footer: {
                        Text("Si lo desactivas deja de aparecer cada mes, pero se conserva lo ya pagado.")
                    }
                    Section {
                        Button("Eliminar gasto fijo", role: .destructive) { confirmarBorrar = true }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(gasto == nil ? "Nuevo gasto fijo" : "Editar gasto fijo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }.disabled(!valido)
                }
            }
            .confirmationDialog("¿Eliminar este gasto fijo?", isPresented: $confirmarBorrar,
                                titleVisibility: .visible) {
                Button("Eliminar", role: .destructive) {
                    if let g = gasto { context.delete(g) }
                    try? context.save()
                    dismiss()
                }
            } message: {
                Text("Los pagos ya marcados se mantienen en el historial.")
            }
        }
    }

    private func guardar() {
        guard let v = Num.parse(importe) else { return }
        let n = nombre.trimmingCharacters(in: .whitespaces)
        if let g = gasto {
            g.nombre = n
            g.importe = v
            g.diaCargo = dia
            g.activo = activo
        } else {
            context.insert(GastoFijo(nombre: n, importe: v, diaCargo: dia))
        }
        try? context.save()
        dismiss()
    }
}

struct GastoVariableForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Categoria.nombre) private var categorias: [Categoria]
    @Query(sort: \Evento.fechaInicio, order: .reverse) private var eventos: [Evento]

    let gasto: GastoVariable?
    let eventoInicial: Evento?
    @State private var eventoSel: PersistentIdentifier?
    @State private var concepto: String
    @State private var categoria: String
    @State private var importe: String
    @State private var fecha: Date
    @State private var confirmarBorrar = false

    init(gasto: GastoVariable?, mes: Date, evento: Evento? = nil) {
        self.gasto = gasto
        self.eventoInicial = evento
        _concepto = State(initialValue: gasto?.concepto ?? "")
        _categoria = State(initialValue: gasto?.categoria ?? "")
        _importe = State(initialValue: gasto.map { Num.texto($0.importe) } ?? "")
        var f = Mes.fechaPorDefecto(mes)
        if let evento, !evento.incluye(.now) { f = evento.fechaInicio }
        _fecha = State(initialValue: gasto?.fecha ?? f)
        _eventoSel = State(initialValue: gasto?.evento?.persistentModelID ?? evento?.persistentModelID)
    }

    private var valido: Bool { Num.parse(importe) != nil && !categoria.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    CampoImporte(texto: $importe)
                    TextField("Concepto (opcional)", text: $concepto)
                    DatePicker("Fecha", selection: $fecha, displayedComponents: .date)
                }

                Section("Categoría") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 14) {
                        ForEach(categorias) { c in
                            let elegida = categoria == c.nombre
                            VStack(spacing: 4) {
                                IconoCirculo(icono: c.icono, color: Paleta.color(c.color), tam: 42)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.primary, lineWidth: elegida ? 3 : 0)
                                            .padding(-4)
                                    )
                                Text(c.nombre)
                                    .font(.caption2)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .opacity(categoria.isEmpty || elegida ? 1 : 0.5)
                            .contentShape(Rectangle())
                            .onTapGesture { categoria = c.nombre }
                        }
                    }
                    .padding(.vertical, 6)
                }

                if !eventos.isEmpty {
                    Section {
                        Picker("Viaje / evento", selection: $eventoSel) {
                            Text("Ninguno").tag(PersistentIdentifier?.none)
                            ForEach(eventos) { e in
                                Text(e.nombre).tag(PersistentIdentifier?.some(e.persistentModelID))
                            }
                        }
                    } footer: {
                        Text("El gasto cuenta igual en su categoría; además se suma al viaje.")
                    }
                }

                if gasto != nil {
                    Section {
                        Button("Eliminar gasto", role: .destructive) { confirmarBorrar = true }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(gasto == nil ? "Nuevo gasto" : "Editar gasto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }.disabled(!valido)
                }
            }
            .onAppear {
                // Si hay un viaje en curso, los gastos nuevos se asignan a él
                if gasto == nil && eventoSel == nil {
                    eventoSel = eventos.first { $0.incluye(fecha) }?.persistentModelID
                }
            }
            .confirmationDialog("¿Eliminar este gasto?", isPresented: $confirmarBorrar,
                                titleVisibility: .visible) {
                Button("Eliminar", role: .destructive) {
                    if let g = gasto { context.delete(g) }
                    try? context.save()
                    dismiss()
                }
            }
        }
    }

    private func guardar() {
        guard let v = Num.parse(importe) else { return }
        let ev = eventos.first { $0.persistentModelID == eventoSel }
        if let g = gasto {
            g.concepto = concepto
            g.categoria = categoria
            g.importe = v
            g.fecha = fecha
            g.evento = ev
        } else {
            let g = GastoVariable(fecha: fecha, concepto: concepto, categoria: categoria, importe: v)
            context.insert(g)
            g.evento = ev
        }
        try? context.save()
        dismiss()
    }
}

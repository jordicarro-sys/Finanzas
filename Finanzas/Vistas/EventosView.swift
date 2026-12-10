import SwiftUI
import SwiftData
import Charts

// MARK: - Lista de viajes / eventos

struct EventosView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Evento.fechaInicio, order: .reverse) private var eventos: [Evento]
    @Query private var gastos: [GastoVariable]

    @State private var nuevo = false
    @State private var borrar: BorradoPendiente?

    var body: some View {
        List {
            if eventos.isEmpty {
                Section {
                    Text("Crea un viaje o evento, por ejemplo «Playa verano 2027», y ve asignándole gastos. Mientras dure el viaje, los gastos nuevos se asignan solos.")
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(eventos) { e in
                NavigationLink {
                    EventoDetalle(evento: e)
                } label: {
                    HStack(spacing: 12) {
                        IconoCirculo(icono: e.icono, color: Paleta.color(e.color), tam: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(e.nombre)
                                if e.incluye(.now) {
                                    Text("EN CURSO")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.green.opacity(0.2), in: Capsule())
                                        .foregroundStyle(.green)
                                }
                            }
                            Text(e.rango)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(e.total.euros).monospacedDigit()
                            Text("\(e.gastos.count) gastos")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .onDelete { idx in
                borrar = BorradoPendiente(
                    items: idx.map { eventos[$0] },
                    mensaje: "Los gastos NO se borran: siguen en Gastos y en su categoría, solo dejan de estar asignados a este viaje.")
            }
        }
        .navigationTitle("Viajes y eventos")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { nuevo = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $nuevo) { EventoForm(evento: nil) }
        .confirmarBorrado($borrar, context: context)
    }
}

// MARK: - Detalle de un viaje

struct EventoDetalle: View {
    let evento: Evento
    @Query private var gastosTodos: [GastoVariable]
    @Query private var categorias: [Categoria]

    @State private var nuevoGasto = false
    @State private var editarEvento = false
    @State private var editVar: GastoVariable?

    private var gastos: [GastoVariable] { evento.gastos.sorted { $0.fecha > $1.fecha } }

    private var porCategoria: [(categoria: String, total: Double)] {
        Dictionary(grouping: evento.gastos, by: { $0.categoria })
            .map { (categoria: $0.key, total: $0.value.reduce(0) { $0 + $1.importe }) }
            .sorted { $0.total > $1.total }
    }

    private var porDia: [(dia: Date, items: [GastoVariable])] {
        Dictionary(grouping: gastos, by: { Calendar.current.startOfDay(for: $0.fecha) })
            .map { (dia: $0.key, items: $0.value) }
            .sorted { $0.dia > $1.dia }
    }

    private func cat(_ n: String) -> Categoria? { categorias.first { $0.nombre == n } }

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    IconoCirculo(icono: evento.icono, color: Paleta.color(evento.color), tam: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Total gastado").font(.caption).foregroundStyle(.secondary)
                        Text(evento.total.euros)
                            .font(.title2.bold())
                            .monospacedDigit()
                        Text("\(evento.rango) · \(evento.dias) días · \((evento.total / Double(evento.dias)).euros)/día")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                if !evento.nota.isEmpty {
                    Label(evento.nota, systemImage: "text.bubble")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if !porCategoria.isEmpty {
                Section("Por categoría") {
                    Chart(porCategoria, id: \.categoria) { c in
                        SectorMark(angle: .value("Importe", c.total),
                                   innerRadius: .ratio(0.6),
                                   angularInset: 2)
                            .foregroundStyle(Paleta.color(cat(c.categoria)?.color ?? "gris"))
                            .cornerRadius(3)
                    }
                    .frame(height: 170)
                    .padding(.vertical, 6)

                    ForEach(porCategoria, id: \.categoria) { c in
                        HStack(spacing: 12) {
                            IconoCirculo(icono: cat(c.categoria)?.icono ?? "tag.fill",
                                         color: Paleta.color(cat(c.categoria)?.color ?? "gris"), tam: 28)
                            Text(c.categoria)
                            Spacer()
                            Text(c.total.euros).monospacedDigit()
                            Text(evento.total > 0
                                 ? (c.total / evento.total).formatted(.percent.precision(.fractionLength(0)))
                                 : "")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 40, alignment: .trailing)
                        }
                    }
                }
            }

            if gastos.isEmpty {
                Section {
                    Text("Sin gastos todavía. Pulsa + para añadir uno.")
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(porDia, id: \.dia) { grupo in
                Section {
                    ForEach(grupo.items) { g in
                        Button { editVar = g } label: {
                            HStack(spacing: 12) {
                                IconoCirculo(icono: cat(g.categoria)?.icono ?? "tag.fill",
                                             color: Paleta.color(cat(g.categoria)?.color ?? "gris"))
                                FilaImporte(titulo: g.concepto.isEmpty ? g.categoria : g.concepto,
                                            subtitulo: g.categoria,
                                            importe: g.importe)
                            }
                        }
                        .tint(Color.primary)
                    }
                } header: {
                    HStack {
                        Text(grupo.dia.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        Spacer()
                        Text(grupo.items.reduce(0) { $0 + $1.importe }.euros)
                    }
                }
            }
        }
        .navigationTitle(evento.nombre)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { editarEvento = true } label: { Image(systemName: "pencil") }
                Button { nuevoGasto = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $nuevoGasto) {
            GastoVariableForm(gasto: nil, mes: evento.fechaInicio, evento: evento)
        }
        .sheet(item: $editVar) { g in GastoVariableForm(gasto: g, mes: g.fecha) }
        .sheet(isPresented: $editarEvento) { EventoForm(evento: evento) }
    }
}

// MARK: - Formulario de viaje

struct EventoForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let evento: Evento?
    @State private var nombre: String
    @State private var icono: String
    @State private var color: String
    @State private var inicio: Date
    @State private var fin: Date
    @State private var nota: String

    private static let iconos = [
        "airplane", "beach.umbrella.fill", "sun.max.fill", "mountain.2.fill", "tent.fill", "car.fill",
        "tram.fill", "ferry.fill", "suitcase.fill", "map.fill", "camera.fill", "snowflake",
        "gift.fill", "birthday.cake.fill", "heart.fill", "party.popper.fill", "house.fill", "star.fill"
    ]

    init(evento: Evento?) {
        self.evento = evento
        _nombre = State(initialValue: evento?.nombre ?? "")
        _icono = State(initialValue: evento?.icono ?? "airplane")
        _color = State(initialValue: evento?.color ?? "azul")
        _inicio = State(initialValue: evento?.fechaInicio ?? .now)
        _fin = State(initialValue: evento?.fechaFin ?? Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now)
        _nota = State(initialValue: evento?.nota ?? "")
    }

    private var valido: Bool {
        !nombre.trimmingCharacters(in: .whitespaces).isEmpty && fin >= Calendar.current.startOfDay(for: inicio)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        IconoCirculo(icono: icono, color: Paleta.color(color), tam: 64)
                        Spacer()
                    }
                    .padding(.vertical, 4)
                    TextField("Nombre (ej. Playa verano 2027)", text: $nombre)
                    DatePicker("Desde", selection: $inicio, displayedComponents: .date)
                    DatePicker("Hasta", selection: $fin, in: inicio..., displayedComponents: .date)
                    TextField("Nota (opcional)", text: $nota, axis: .vertical)
                        .lineLimit(1...4)
                } footer: {
                    Text("Los gastos con fecha dentro de estos días se asignan solos a este viaje al crearlos.")
                }

                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(Paleta.nombres, id: \.self) { n in
                            Circle()
                                .fill(Paleta.color(n))
                                .frame(width: 34, height: 34)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary, lineWidth: n == color ? 3 : 0)
                                        .padding(-4)
                                )
                                .onTapGesture { color = n }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("Icono") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                        ForEach(Self.iconos, id: \.self) { i in
                            Image(systemName: i)
                                .font(.title3)
                                .foregroundStyle(i == icono ? Paleta.color(color) : Color.primary)
                                .frame(width: 44, height: 44)
                                .background(i == icono ? Paleta.color(color).opacity(0.2) : Color.clear,
                                            in: RoundedRectangle(cornerRadius: 10))
                                .onTapGesture { icono = i }
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(evento == nil ? "Nuevo viaje" : "Editar viaje")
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
        let n = nombre.trimmingCharacters(in: .whitespaces)
        let t = nota.trimmingCharacters(in: .whitespacesAndNewlines)
        if let e = evento {
            e.nombre = n
            e.icono = icono
            e.color = color
            e.fechaInicio = inicio
            e.fechaFin = fin
            e.nota = t
        } else {
            context.insert(Evento(nombre: n, icono: icono, color: color, fechaInicio: inicio, fechaFin: fin, nota: t))
        }
        try? context.save()
        dismiss()
    }
}

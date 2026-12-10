import SwiftUI
import SwiftData
import Charts

// MARK: - Lista de categorías (consultar + gestionar)

struct CategoriasView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Categoria.nombre) private var categorias: [Categoria]
    @Query private var gastos: [GastoVariable]

    @State private var nueva = false
    @State private var editar: Categoria?
    @State private var borrar: Categoria?

    private func total(_ n: String) -> Double {
        gastos.filter { $0.categoria == n }.reduce(0) { $0 + $1.importe }
    }

    private func totalMes(_ n: String) -> Double {
        gastos.filter { $0.categoria == n && Mes.mismoMes($0.fecha, .now) }.reduce(0) { $0 + $1.importe }
    }

    var body: some View {
        List {
            Section {
                ForEach(categorias) { c in
                    NavigationLink {
                        CategoriaDetalle(nombre: c.nombre)
                    } label: {
                        HStack(spacing: 12) {
                            IconoCirculo(icono: c.icono, color: Paleta.color(c.color), tam: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.nombre)
                                Text("Este mes: \(totalMes(c.nombre).euros)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(total(c.nombre).euros)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        Button("Borrar") { borrar = c }.tint(.red)
                        Button("Editar") { editar = c }.tint(.blue)
                    }
                }
            } footer: {
                Text("A la derecha, el total histórico. Toca una categoría para ver sus gastos; desliza para editarla o borrarla.")
            }
        }
        .navigationTitle("Categorías")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { nueva = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $nueva) { CategoriaForm(categoria: nil) }
        .sheet(item: $editar) { c in CategoriaForm(categoria: c) }
        .confirmationDialog("¿Borrar esta categoría?",
                            isPresented: Binding(get: { borrar != nil },
                                                 set: { if !$0 { borrar = nil } }),
                            titleVisibility: .visible,
                            presenting: borrar) { c in
            Button("Borrar \(c.nombre)", role: .destructive) {
                eliminar(c)
            }
        } message: { _ in
            Text("Sus gastos pasarán a la categoría «Otros».")
        }
    }

    private func eliminar(_ c: Categoria) {
        let nombre = c.nombre
        for g in gastos where g.categoria == nombre {
            g.categoria = "Otros"
        }
        context.delete(c)
        if nombre != "Otros" && !categorias.contains(where: { $0.nombre == "Otros" }) {
            context.insert(Categoria(nombre: "Otros", icono: "ellipsis.circle.fill", color: "gris", orden: 99))
        }
        try? context.save()
        borrar = nil
    }
}

// MARK: - Detalle de una categoría

struct PuntoMes: Identifiable {
    let mes: Date
    let valor: Double
    var id: Date { mes }
}

struct CategoriaDetalle: View {
    let nombre: String
    @Query(sort: \GastoVariable.fecha, order: .reverse) private var todos: [GastoVariable]
    @Query private var categorias: [Categoria]
    @State private var editVar: GastoVariable?

    private var cat: Categoria? { categorias.first { $0.nombre == nombre } }
    private var color: Color { Paleta.color(cat?.color ?? "gris") }
    private var gastos: [GastoVariable] { todos.filter { $0.categoria == nombre } }

    private var porMes: [(mes: Date, items: [GastoVariable])] {
        Dictionary(grouping: gastos, by: { Mes.inicio($0.fecha) })
            .map { (mes: $0.key, items: $0.value) }
            .sorted { $0.mes > $1.mes }
    }

    private var ultimos12: [PuntoMes] {
        let hoy = Mes.inicio(.now)
        return (0..<12).reversed().map { i in
            let m = Mes.sumar(-i, a: hoy)
            let v = gastos.filter { Mes.mismoMes($0.fecha, m) }.reduce(0) { $0 + $1.importe }
            return PuntoMes(mes: m, valor: v)
        }
    }

    private var mediaMensual: Double {
        ultimos12.reduce(0) { $0 + $1.valor } / 12
    }

    private var totalHistorico: Double {
        gastos.reduce(0) { $0 + $1.importe }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    IconoCirculo(icono: cat?.icono ?? "tag.fill", color: color, tam: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Total histórico").font(.caption).foregroundStyle(.secondary)
                        Text(totalHistorico.euros)
                            .font(.title2.bold())
                            .monospacedDigit()
                        Text("Media últimos 12 meses: \(mediaMensual.euros)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Chart(ultimos12) { p in
                    BarMark(x: .value("Mes", p.mes, unit: .month),
                            y: .value("Gasto", p.valor))
                        .foregroundStyle(color)
                        .cornerRadius(3)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month, count: 2)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated))
                    }
                }
                .frame(height: 160)
                .padding(.vertical, 6)
            }

            if gastos.isEmpty {
                Section {
                    Text("Todavía no hay gastos en esta categoría.").foregroundStyle(.secondary)
                }
            }

            ForEach(porMes, id: \.mes) { grupo in
                Section {
                    ForEach(grupo.items) { g in
                        Button { editVar = g } label: {
                            FilaImporte(titulo: g.concepto.isEmpty ? nombre : g.concepto,
                                        subtitulo: g.fecha.formatted(date: .abbreviated, time: .omitted),
                                        importe: g.importe)
                        }
                        .tint(Color.primary)
                    }
                } header: {
                    HStack {
                        Text(Mes.titulo(grupo.mes))
                        Spacer()
                        Text(grupo.items.reduce(0) { $0 + $1.importe }.euros)
                    }
                }
            }
        }
        .navigationTitle(nombre)
        .sheet(item: $editVar) { g in GastoVariableForm(gasto: g, mes: g.fecha) }
    }
}

// MARK: - Formulario de categoría

struct CategoriaForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var gastos: [GastoVariable]
    @Query private var categorias: [Categoria]

    let categoria: Categoria?
    @State private var nombre: String
    @State private var icono: String
    @State private var color: String

    init(categoria: Categoria?) {
        self.categoria = categoria
        _nombre = State(initialValue: categoria?.nombre ?? "")
        _icono = State(initialValue: categoria?.icono ?? "tag.fill")
        _color = State(initialValue: categoria?.color ?? "azul")
    }

    private var nombreLimpio: String { nombre.trimmingCharacters(in: .whitespaces) }

    private var duplicado: Bool {
        categorias.contains {
            $0.nombre.lowercased() == nombreLimpio.lowercased()
                && $0.persistentModelID != categoria?.persistentModelID
        }
    }

    private var valido: Bool { !nombreLimpio.isEmpty && !duplicado }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        IconoCirculo(icono: icono, color: Paleta.color(color), tam: 72)
                        Spacer()
                    }
                    .padding(.vertical, 6)
                    TextField("Nombre (ej. Gasolina, Comida…)", text: $nombre)
                    if duplicado {
                        Text("Ya existe una categoría con ese nombre")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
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
                        ForEach(Paleta.iconos, id: \.self) { i in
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
            .navigationTitle(categoria == nil ? "Nueva categoría" : "Editar categoría")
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
        let n = nombreLimpio
        if let c = categoria {
            let anterior = c.nombre
            if anterior != n {
                for g in gastos where g.categoria == anterior {
                    g.categoria = n
                }
            }
            c.nombre = n
            c.icono = icono
            c.color = color
        } else {
            context.insert(Categoria(nombre: n, icono: icono, color: color, orden: categorias.count))
        }
        try? context.save()
        dismiss()
    }
}

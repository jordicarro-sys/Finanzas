import SwiftUI
import SwiftData

struct IngresosView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Ingreso.fecha, order: .reverse) private var ingresos: [Ingreso]

    @State private var mes = Mes.inicio(.now)
    @State private var nuevo = false
    @State private var editando: Ingreso?
    @State private var borrar: BorradoPendiente?

    private var delMes: [Ingreso] { ingresos.filter { Mes.mismoMes($0.fecha, mes) } }
    private var delMesAnterior: [Ingreso] {
        let ant = Mes.sumar(-1, a: mes)
        return ingresos.filter { Mes.mismoMes($0.fecha, ant) }
    }
    private var total: Double { delMes.reduce(0) { $0 + $1.importe } }

    var body: some View {
        NavigationStack {
            List {
                Section { SelectorMes(mes: $mes) }

                Section {
                    HStack {
                        Text("Total del mes").bold()
                        Spacer()
                        Text(total.euros).bold().foregroundStyle(.green).monospacedDigit()
                    }
                }

                Section("Ingresos") {
                    if delMes.isEmpty {
                        Text("Sin ingresos este mes").foregroundStyle(.secondary)
                    }
                    ForEach(delMes) { i in
                        Button { editando = i } label: {
                            FilaImporte(titulo: i.tipoEnum.rawValue,
                                        subtitulo: i.nota.isEmpty
                                            ? i.fecha.formatted(date: .abbreviated, time: .omitted)
                                            : i.nota,
                                        importe: i.importe,
                                        color: .green,
                                        icono: i.tipoEnum.icono)
                        }
                        .tint(Color.primary)
                    }
                    .onDelete { idx in
                        let lista = delMes
                        borrar = BorradoPendiente(items: idx.map { lista[$0] },
                                                  mensaje: "Se eliminará este ingreso.")
                    }
                }

                if delMes.isEmpty && !delMesAnterior.isEmpty {
                    Section {
                        Button {
                            copiarAnterior()
                        } label: {
                            Label("Copiar ingresos del mes anterior", systemImage: "doc.on.doc")
                        }
                    }
                }
            }
            .navigationTitle("Ingresos")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { nuevo = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $nuevo) { IngresoForm(ingreso: nil, mes: mes) }
            .sheet(item: $editando) { i in IngresoForm(ingreso: i, mes: mes) }
            .confirmarBorrado($borrar, context: context)
        }
    }

    private func copiarAnterior() {
        for i in delMesAnterior {
            context.insert(Ingreso(fecha: Mes.sumar(1, a: i.fecha), tipo: i.tipoEnum,
                                   importe: i.importe, nota: i.nota))
        }
        try? context.save()
    }
}

struct IngresoForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let ingreso: Ingreso?
    @State private var tipo: TipoIngreso
    @State private var importe: String
    @State private var fecha: Date
    @State private var nota: String

    init(ingreso: Ingreso?, mes: Date) {
        self.ingreso = ingreso
        _tipo = State(initialValue: ingreso?.tipoEnum ?? .nomina)
        _importe = State(initialValue: ingreso.map { Num.texto($0.importe) } ?? "")
        _fecha = State(initialValue: ingreso?.fecha ?? Mes.fechaPorDefecto(mes))
        _nota = State(initialValue: ingreso?.nota ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Tipo", selection: $tipo) {
                    ForEach(TipoIngreso.allCases) { t in
                        Label(t.rawValue, systemImage: t.icono).tag(t)
                    }
                }
                CampoImporte(texto: $importe)
                DatePicker("Fecha", selection: $fecha, displayedComponents: .date)
                TextField("Nota (opcional)", text: $nota)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(ingreso == nil ? "Nuevo ingreso" : "Editar ingreso")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }
                        .disabled(Num.parse(importe) == nil)
                }
            }
        }
    }

    private func guardar() {
        guard let v = Num.parse(importe) else { return }
        if let i = ingreso {
            i.tipo = tipo.rawValue
            i.importe = v
            i.fecha = fecha
            i.nota = nota
        } else {
            context.insert(Ingreso(fecha: fecha, tipo: tipo, importe: v, nota: nota))
        }
        try? context.save()
        dismiss()
    }
}

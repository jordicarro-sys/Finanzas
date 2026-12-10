import SwiftUI
import SwiftData
import Charts

struct DatosMes {
    let mes: Date
    let ingresos: Double
    let fijos: Double
    let variables: Double
    let porCategoria: [String: Double]

    var gastos: Double { fijos + variables }
    var balance: Double { ingresos - gastos }
}

struct PuntoSerie: Identifiable {
    let mes: Date
    let tipo: String
    let valor: Double
    var id: String { "\(mes.timeIntervalSince1970)-\(tipo)" }
}

struct ComparativaView: View {
    @Query private var ingresos: [Ingreso]
    @Query private var pagos: [PagoFijo]
    @Query private var variables: [GastoVariable]
    @Query private var categorias: [Categoria]

    @State private var mesA = Mes.inicio(.now)
    @State private var mesB = Mes.sumar(-1, a: Mes.inicio(.now))

    private func datos(_ m: Date) -> DatosMes {
        let clave = Mes.clave(m)
        let vars = variables.filter { Mes.mismoMes($0.fecha, m) }
        var pc: [String: Double] = [:]
        for g in vars { pc[g.categoria, default: 0] += g.importe }
        return DatosMes(
            mes: m,
            ingresos: ingresos.filter { Mes.mismoMes($0.fecha, m) }.reduce(0) { $0 + $1.importe },
            fijos: pagos.filter { $0.mes == clave }.reduce(0) { $0 + $1.importe },
            variables: vars.reduce(0) { $0 + $1.importe },
            porCategoria: pc
        )
    }

    private var ultimos12: [DatosMes] {
        let hoy = Mes.inicio(.now)
        return (0..<12).reversed().map { datos(Mes.sumar(-$0, a: hoy)) }
    }

    private var serie: [PuntoSerie] {
        ultimos12.flatMap { d in
            [PuntoSerie(mes: d.mes, tipo: "Ingresos", valor: d.ingresos),
             PuntoSerie(mes: d.mes, tipo: "Gastos", valor: d.gastos)]
        }
    }

    private func corto(_ m: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.dateFormat = "LLL yy"
        return f.string(from: m).capitalized
    }

    private func categoriasOrdenadas(_ a: DatosMes, _ b: DatosMes) -> [String] {
        let todas = Set(a.porCategoria.keys).union(b.porCategoria.keys)
        func peso(_ n: String) -> Double {
            let x = a.porCategoria[n] ?? 0
            let y = b.porCategoria[n] ?? 0
            return max(x, y)
        }
        return todas.sorted { peso($0) > peso($1) }
    }

    private func dif(_ v: Double) -> String {
        (v > 0 ? "+" : "") + v.euros
    }

    var body: some View {
        let a = datos(mesA)
        let b = datos(mesB)
        let cats = categoriasOrdenadas(a, b)

        List {
            Section("Últimos 12 meses") {
                Chart(serie) { p in
                    BarMark(x: .value("Mes", p.mes, unit: .month),
                            y: .value("Importe", p.valor))
                        .foregroundStyle(by: .value("Tipo", p.tipo))
                        .position(by: .value("Tipo", p.tipo))
                        .cornerRadius(2)
                }
                .chartForegroundStyleScale(["Ingresos": Color.green, "Gastos": Color.red])
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month, count: 2)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated))
                    }
                }
                .frame(height: 200)
                .padding(.vertical, 6)
            }

            Section("Comparar dos meses") {
                HStack {
                    Circle().fill(Color.blue).frame(width: 10, height: 10)
                    SelectorMes(mes: $mesA)
                }
                HStack {
                    Circle().fill(Color.orange).frame(width: 10, height: 10)
                    SelectorMes(mes: $mesB)
                }

                Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 10) {
                    GridRow {
                        Text("").gridColumnAlignment(.leading)
                        Text(corto(mesA)).bold().foregroundStyle(.blue)
                        Text(corto(mesB)).bold().foregroundStyle(.orange)
                        Text("Dif.").bold()
                    }
                    Divider()
                    GridRow {
                        Text("Ingresos")
                        Text(a.ingresos.euros)
                        Text(b.ingresos.euros)
                        Text(dif(a.ingresos - b.ingresos))
                            .foregroundStyle(a.ingresos - b.ingresos >= 0 ? Color.green : Color.red)
                    }
                    GridRow {
                        Text("Fijos")
                        Text(a.fijos.euros)
                        Text(b.fijos.euros)
                        Text(dif(a.fijos - b.fijos))
                            .foregroundStyle(a.fijos - b.fijos <= 0 ? Color.green : Color.red)
                    }
                    GridRow {
                        Text("Variables")
                        Text(a.variables.euros)
                        Text(b.variables.euros)
                        Text(dif(a.variables - b.variables))
                            .foregroundStyle(a.variables - b.variables <= 0 ? Color.green : Color.red)
                    }
                    Divider()
                    GridRow {
                        Text("Balance").bold()
                        Text(a.balance.euros).bold()
                        Text(b.balance.euros).bold()
                        Text(dif(a.balance - b.balance)).bold()
                            .foregroundStyle(a.balance - b.balance >= 0 ? Color.green : Color.red)
                    }
                }
                .font(.footnote)
                .monospacedDigit()
                .padding(.vertical, 4)
            }

            if !cats.isEmpty {
                Section("Gastos variables por categoría") {
                    ForEach(cats, id: \.self) { n in
                        let cat = categorias.first { $0.nombre == n }
                        let va = a.porCategoria[n] ?? 0
                        let vb = b.porCategoria[n] ?? 0
                        HStack(spacing: 10) {
                            IconoCirculo(icono: cat?.icono ?? "tag.fill",
                                         color: Paleta.color(cat?.color ?? "gris"), tam: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(n)
                                HStack(spacing: 6) {
                                    Text(va.euros).foregroundStyle(.blue)
                                    Text("vs").foregroundStyle(.secondary)
                                    Text(vb.euros).foregroundStyle(.orange)
                                }
                                .font(.caption)
                                .monospacedDigit()
                            }
                            Spacer()
                            Text(dif(va - vb))
                                .font(.subheadline)
                                .monospacedDigit()
                                .foregroundStyle(va - vb <= 0 ? Color.green : Color.red)
                        }
                    }
                }
            }

            Section("Balance mensual") {
                ForEach(ultimos12.reversed(), id: \.mes) { d in
                    HStack {
                        Text(Mes.titulo(d.mes))
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(d.balance.euros)
                                .monospacedDigit()
                                .foregroundStyle(d.balance >= 0 ? Color.green : Color.red)
                            Text("\(d.ingresos.euros) − \(d.gastos.euros)")
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Comparativa")
    }
}

import SwiftUI
import SwiftData
import Charts

struct Porcion: Identifiable {
    let nombre: String
    let valor: Double
    var id: String { nombre }
}

struct ResumenView: View {
    @Query private var ingresos: [Ingreso]
    @Query private var pagos: [PagoFijo]
    @Query private var variables: [GastoVariable]
    @Query private var movimientos: [MovimientoAhorro]
    @Query private var operaciones: [Operacion]
    @Query(sort: \CuentaAhorro.orden) private var cuentas: [CuentaAhorro]
    @Query private var activos: [Activo]
    @Query private var fijos: [GastoFijo]
    @Query private var configs: [Config]

    @State private var mostrarAjustes = false

    private var mes: Date { Mes.inicio(.now) }
    private var clave: String { Mes.clave(.now) }

    private var principal: Double {
        Calculos.saldoPrincipal(saldoInicial: configs.first?.saldoInicial ?? 0,
                                ingresos: ingresos, pagos: pagos, variables: variables,
                                movimientos: movimientos, operaciones: operaciones)
    }
    private var ahorro: Double { cuentas.reduce(0) { $0 + $1.saldo } }
    private var invertido: Double { activos.reduce(0) { $0 + $1.invertido } }
    private var valorInv: Double { activos.reduce(0) { $0 + $1.valorActual } }
    private var patrimonio: Double { principal + ahorro + valorInv }

    // Mes actual
    private var ingresosMes: Double {
        ingresos.filter { Mes.mismoMes($0.fecha, mes) }.reduce(0) { $0 + $1.importe }
    }
    private var fijosPagadosMes: Double {
        pagos.filter { $0.mes == clave }.reduce(0) { $0 + $1.importe }
    }
    private var variablesMes: Double {
        variables.filter { Mes.mismoMes($0.fecha, mes) }.reduce(0) { $0 + $1.importe }
    }
    private var fijosPendientes: [GastoFijo] {
        fijos.filter { g in
            g.activo && !pagos.contains { $0.mes == clave && $0.gasto?.persistentModelID == g.persistentModelID }
        }
    }

    /// Patrimonio al final de cada uno de los últimos 12 meses.
    /// Meses pasados: inversiones a precio de compra. Mes actual: a precio actual.
    private var evolucion: [PuntoMes] {
        let hoy = Mes.inicio(.now)
        let saldoIni = configs.first?.saldoInicial ?? 0
        return (0..<12).reversed().map { i in
            let m = Mes.sumar(-i, a: hoy)
            if i == 0 {
                return PuntoMes(mes: m, valor: patrimonio)
            }
            let fin = Mes.fin(m)
            let p = Calculos.saldoPrincipal(saldoInicial: saldoIni, ingresos: ingresos, pagos: pagos,
                                            variables: variables, movimientos: movimientos,
                                            operaciones: operaciones, hasta: fin)
            let a = Calculos.ahorro(movimientos, hasta: fin)
            let inv = Calculos.costeInversiones(operaciones, hasta: fin)
            return PuntoMes(mes: m, valor: p + a + inv)
        }
    }

    private var porciones: [Porcion] {
        [Porcion(nombre: "Cuenta principal", valor: principal),
         Porcion(nombre: "Ahorro", valor: ahorro),
         Porcion(nombre: "Inversiones", valor: valorInv)]
            .filter { $0.valor > 0 }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Patrimonio total")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(patrimonio.euros)
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    .padding(.vertical, 4)

                    if !porciones.isEmpty {
                        Chart(porciones) { p in
                            SectorMark(angle: .value("Importe", p.valor),
                                       innerRadius: .ratio(0.6),
                                       angularInset: 2)
                                .foregroundStyle(by: .value("Tipo", p.nombre))
                                .cornerRadius(4)
                        }
                        .chartForegroundStyleScale([
                            "Cuenta principal": Color.orange,
                            "Ahorro": Color.blue,
                            "Inversiones": Color.purple
                        ])
                        .frame(height: 180)
                        .padding(.vertical, 6)
                    }
                }

                Section {
                    Chart(evolucion) { p in
                        AreaMark(x: .value("Mes", p.mes, unit: .month),
                                 y: .value("Patrimonio", p.valor))
                            .foregroundStyle(
                                LinearGradient(colors: [Color.green.opacity(0.35), Color.green.opacity(0.02)],
                                               startPoint: .top, endPoint: .bottom))
                            .interpolationMethod(.monotone)
                        LineMark(x: .value("Mes", p.mes, unit: .month),
                                 y: .value("Patrimonio", p.valor))
                            .foregroundStyle(Color.green)
                            .interpolationMethod(.monotone)
                            .symbol(.circle)
                            .symbolSize(18)
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .month, count: 2)) { _ in
                            AxisValueLabel(format: .dateTime.month(.abbreviated))
                        }
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 170)
                    .padding(.vertical, 6)
                } header: {
                    Text("Evolución del patrimonio (12 meses)")
                } footer: {
                    Text("En meses anteriores, las inversiones se valoran a precio de compra.")
                }

                Section {
                    NavigationLink {
                        ComparativaView()
                    } label: {
                        Label("Comparativa entre meses", systemImage: "chart.bar.xaxis")
                    }
                    NavigationLink {
                        BuscarView()
                    } label: {
                        Label("Buscar movimientos", systemImage: "magnifyingglass")
                    }
                }

                Section("Dónde está el dinero") {
                    FilaImporte(titulo: "Cuenta principal", importe: principal,
                                color: principal >= 0 ? .primary : .red, icono: "creditcard.fill")
                    FilaImporte(titulo: "Ahorro", importe: ahorro, color: .blue, icono: "banknote.fill")
                    ForEach(cuentas) { c in
                        FilaImporte(titulo: "   " + c.nombre, importe: c.saldo, color: .secondary)
                            .font(.subheadline)
                    }
                    FilaImporte(titulo: "Inversiones",
                                subtitulo: "Invertido \(invertido.euros)",
                                importe: valorInv, color: .purple,
                                icono: "chart.line.uptrend.xyaxis")
                    if invertido > 0 {
                        FilaImporte(titulo: "   Ganancia / pérdida",
                                    importe: valorInv - invertido,
                                    color: valorInv - invertido >= 0 ? .green : .red)
                            .font(.subheadline)
                    }
                }

                Section(Mes.titulo(mes)) {
                    FilaImporte(titulo: "Ingresos", importe: ingresosMes, color: .green)
                    FilaImporte(titulo: "Gastos fijos pagados", importe: fijosPagadosMes, color: .red)
                    FilaImporte(titulo: "Gastos variables", importe: variablesMes, color: .red)
                    if !fijosPendientes.isEmpty {
                        FilaImporte(titulo: "Fijos pendientes",
                                    subtitulo: fijosPendientes.map(\.nombre).joined(separator: ", "),
                                    importe: fijosPendientes.reduce(0) { $0 + $1.importe },
                                    color: .orange)
                    }
                    let balance = ingresosMes - fijosPagadosMes - variablesMes
                    FilaImporte(titulo: "Balance del mes", importe: balance,
                                color: balance >= 0 ? .green : .red)
                        .bold()
                }
            }
            .navigationTitle("Resumen")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { mostrarAjustes = true } label: { Image(systemName: "gearshape") }
                }
            }
            .sheet(isPresented: $mostrarAjustes) {
                AjustesView(saldoCalculado: principal)
            }
        }
    }
}

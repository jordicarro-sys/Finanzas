import SwiftUI
import SwiftData

struct BuscarView: View {
    @Query(sort: \GastoVariable.fecha, order: .reverse) private var variables: [GastoVariable]
    @Query(sort: \PagoFijo.fechaPago, order: .reverse) private var pagos: [PagoFijo]
    @Query(sort: \Ingreso.fecha, order: .reverse) private var ingresos: [Ingreso]
    @Query private var categorias: [Categoria]

    @State private var texto = ""
    @State private var editVar: GastoVariable?
    @State private var editIng: Ingreso?

    private var consulta: String { texto.trimmingCharacters(in: .whitespaces) }

    /// Coincide por texto (sin tildes ni mayúsculas) o por importe
    private func coincide(_ campos: [String], _ importe: Double) -> Bool {
        let q = consulta
        guard !q.isEmpty else { return false }
        if let n = Num.parse(q) {
            if abs(n - importe) < 0.005 { return true }
            // "45" encuentra 45,00 y 45,90
            if !q.contains(",") && !q.contains("."), Int(importe) == Int(n) { return true }
        }
        let nq = Texto.norm(q)
        return campos.contains { Texto.norm($0).contains(nq) }
    }

    private var resVariables: [GastoVariable] {
        variables.filter { coincide([$0.concepto, $0.categoria, $0.evento?.nombre ?? ""], $0.importe) }
    }
    private var resPagos: [PagoFijo] {
        pagos.filter { coincide([$0.concepto], $0.importe) }
    }
    private var resIngresos: [Ingreso] {
        ingresos.filter { coincide([$0.tipo, $0.nota], $0.importe) }
    }

    private func cat(_ n: String) -> Categoria? { categorias.first { $0.nombre == n } }
    private func fecha(_ d: Date) -> String { d.formatted(date: .abbreviated, time: .omitted) }

    var body: some View {
        List {
            if consulta.isEmpty {
                Section {
                    Text("Escribe un concepto (ej. «gasolina», «Mercadona»), una categoría, un viaje o un importe (ej. «45» o «45,90»).")
                        .foregroundStyle(.secondary)
                }
            } else if resVariables.isEmpty && resPagos.isEmpty && resIngresos.isEmpty {
                ContentUnavailableView.search(text: consulta)
            }

            if !resVariables.isEmpty {
                Section {
                    ForEach(resVariables) { g in
                        Button { editVar = g } label: {
                            HStack(spacing: 12) {
                                IconoCirculo(icono: cat(g.categoria)?.icono ?? "tag.fill",
                                             color: Paleta.color(cat(g.categoria)?.color ?? "gris"))
                                FilaImporte(titulo: g.concepto.isEmpty ? g.categoria : g.concepto,
                                            subtitulo: "\(g.categoria) · \(fecha(g.fecha))",
                                            importe: g.importe)
                            }
                        }
                        .tint(Color.primary)
                    }
                } header: {
                    cabecera("Gastos variables", resVariables.reduce(0) { $0 + $1.importe }, resVariables.count)
                }
            }

            if !resPagos.isEmpty {
                Section {
                    ForEach(resPagos) { p in
                        FilaImporte(titulo: p.concepto, subtitulo: fecha(p.fechaPago), importe: p.importe)
                    }
                } header: {
                    cabecera("Gastos fijos pagados", resPagos.reduce(0) { $0 + $1.importe }, resPagos.count)
                }
            }

            if !resIngresos.isEmpty {
                Section {
                    ForEach(resIngresos) { i in
                        Button { editIng = i } label: {
                            FilaImporte(titulo: i.tipo,
                                        subtitulo: i.nota.isEmpty ? fecha(i.fecha) : "\(i.nota) · \(fecha(i.fecha))",
                                        importe: i.importe, color: .green)
                        }
                        .tint(Color.primary)
                    }
                } header: {
                    cabecera("Ingresos", resIngresos.reduce(0) { $0 + $1.importe }, resIngresos.count)
                }
            }
        }
        .navigationTitle("Buscar")
        .searchable(text: $texto,
                    placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Concepto, categoría o importe")
        .sheet(item: $editVar) { g in GastoVariableForm(gasto: g, mes: g.fecha) }
        .sheet(item: $editIng) { i in IngresoForm(ingreso: i, mes: i.fecha) }
    }

    private func cabecera(_ titulo: String, _ total: Double, _ n: Int) -> some View {
        HStack {
            Text("\(titulo) (\(n))")
            Spacer()
            Text(total.euros)
        }
    }
}

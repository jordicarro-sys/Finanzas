import SwiftUI
import SwiftData

@main
struct FinanzasApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.locale, Locale(identifier: "es_ES"))
        }
        .modelContainer(for: [
            Ingreso.self,
            GastoFijo.self,
            PagoFijo.self,
            GastoVariable.self,
            CuentaAhorro.self,
            MovimientoAhorro.self,
            Activo.self,
            Operacion.self,
            Config.self
        ])
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var context

    var body: some View {
        TabView {
            ResumenView()
                .tabItem { Label("Resumen", systemImage: "house.fill") }
            IngresosView()
                .tabItem { Label("Ingresos", systemImage: "arrow.down.circle.fill") }
            GastosView()
                .tabItem { Label("Gastos", systemImage: "arrow.up.circle.fill") }
            AhorroView()
                .tabItem { Label("Ahorro", systemImage: "banknote.fill") }
            InversionesView()
                .tabItem { Label("Inversiones", systemImage: "chart.line.uptrend.xyaxis") }
        }
        .onAppear { Semilla.preparar(context) }
    }
}

enum Semilla {
    static func preparar(_ context: ModelContext) {
        let configs = (try? context.fetch(FetchDescriptor<Config>())) ?? []
        if configs.isEmpty {
            context.insert(Config())
        }
        let cuentas = (try? context.fetch(FetchDescriptor<CuentaAhorro>())) ?? []
        if cuentas.isEmpty {
            context.insert(CuentaAhorro(nombre: "Colchón", orden: 0))
            context.insert(CuentaAhorro(nombre: "Ahorro varios", orden: 1))
        }
        try? context.save()
    }
}

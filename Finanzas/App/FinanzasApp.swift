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
            Categoria.self,
            Evento.self,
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
    @Environment(\.scenePhase) private var fase
    @AppStorage("usarFaceID") private var usarFaceID = true
    @StateObject private var bloqueo = Bloqueo()
    @State private var volverABloquear = false

    var body: some View {
        ZStack {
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

            if usarFaceID && !bloqueo.desbloqueado {
                PantallaBloqueo { bloqueo.autenticar() }
            }
        }
        .onAppear {
            Semilla.preparar(context)
            if usarFaceID {
                bloqueo.autenticar()
            } else {
                bloqueo.desbloqueado = true
            }
        }
        .onChange(of: fase) { _, nueva in
            if nueva == .background {
                try? context.save()
                _ = try? CopiaICloud.copiar(context)
                if usarFaceID {
                    bloqueo.desbloqueado = false
                    volverABloquear = true
                }
            } else if nueva == .active && volverABloquear {
                volverABloquear = false
                bloqueo.autenticar()
            }
        }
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

        let categorias = (try? context.fetch(FetchDescriptor<Categoria>())) ?? []
        if categorias.isEmpty {
            for (i, c) in CategoriasBase.lista.enumerated() {
                context.insert(Categoria(nombre: c.nombre, icono: c.icono, color: c.color, orden: i))
            }
            // Categorías que ya se usaban en gastos y no están en la lista base
            let gastos = (try? context.fetch(FetchDescriptor<GastoVariable>())) ?? []
            let base = Set(CategoriasBase.lista.map { $0.nombre })
            for n in Set(gastos.map { $0.categoria }).subtracting(base) where !n.isEmpty {
                context.insert(Categoria(nombre: n, icono: "tag.fill", color: "gris", orden: 99))
            }
        }
        try? context.save()
    }
}

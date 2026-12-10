import Foundation
import SwiftData

// MARK: - Ingresos

enum TipoIngreso: String, CaseIterable, Identifiable {
    case nomina = "Nómina"
    case pension = "Pensión"
    case orfandad = "Pensión orfandad"
    case extra = "Ingreso extra"

    var id: String { rawValue }

    var icono: String {
        switch self {
        case .nomina: return "briefcase.fill"
        case .pension: return "building.columns.fill"
        case .orfandad: return "person.2.fill"
        case .extra: return "plus.circle.fill"
        }
    }
}

@Model
final class Ingreso {
    var fecha: Date
    var tipo: String
    var importe: Double
    var nota: String

    init(fecha: Date, tipo: TipoIngreso, importe: Double, nota: String) {
        self.fecha = fecha
        self.tipo = tipo.rawValue
        self.importe = importe
        self.nota = nota
    }

    var tipoEnum: TipoIngreso { TipoIngreso(rawValue: tipo) ?? .extra }
}

// MARK: - Gastos

struct CategoriaBase {
    let nombre: String
    let icono: String
    let color: String
}

enum CategoriasBase {
    static let lista: [CategoriaBase] = [
        CategoriaBase(nombre: "Supermercado", icono: "cart.fill", color: "verde"),
        CategoriaBase(nombre: "Combustible", icono: "fuelpump.fill", color: "naranja"),
        CategoriaBase(nombre: "Coche", icono: "car.fill", color: "azul"),
        CategoriaBase(nombre: "Restaurantes", icono: "fork.knife", color: "rojo"),
        CategoriaBase(nombre: "Ocio", icono: "gamecontroller.fill", color: "morado"),
        CategoriaBase(nombre: "Ropa", icono: "tshirt.fill", color: "rosa"),
        CategoriaBase(nombre: "Salud", icono: "cross.case.fill", color: "menta"),
        CategoriaBase(nombre: "Hogar", icono: "house.fill", color: "marron"),
        CategoriaBase(nombre: "Educación", icono: "graduationcap.fill", color: "indigo"),
        CategoriaBase(nombre: "Regalos", icono: "gift.fill", color: "amarillo"),
        CategoriaBase(nombre: "Otros", icono: "ellipsis.circle.fill", color: "gris")
    ]
}

@Model
final class Categoria {
    var nombre: String
    var icono: String
    var color: String
    var orden: Int = 0

    init(nombre: String, icono: String, color: String, orden: Int = 0) {
        self.nombre = nombre
        self.icono = icono
        self.color = color
        self.orden = orden
    }
}

@Model
final class GastoFijo {
    var nombre: String
    var importe: Double
    var diaCargo: Int
    var activo: Bool
    @Relationship(deleteRule: .nullify, inverse: \PagoFijo.gasto)
    var pagos: [PagoFijo] = []

    init(nombre: String, importe: Double, diaCargo: Int) {
        self.nombre = nombre
        self.importe = importe
        self.diaCargo = diaCargo
        self.activo = true
    }
}

@Model
final class PagoFijo {
    var mes: String          // "2026-12"
    var concepto: String
    var importe: Double
    var fechaPago: Date
    var gasto: GastoFijo?

    init(mes: String, concepto: String, importe: Double, fechaPago: Date) {
        self.mes = mes
        self.concepto = concepto
        self.importe = importe
        self.fechaPago = fechaPago
    }
}

@Model
final class GastoVariable {
    var fecha: Date
    var concepto: String
    var categoria: String    // nombre de la Categoria
    var importe: Double
    var evento: Evento? = nil

    init(fecha: Date, concepto: String, categoria: String, importe: Double) {
        self.fecha = fecha
        self.concepto = concepto
        self.categoria = categoria
        self.importe = importe
    }
}

// MARK: - Viajes y eventos

@Model
final class Evento {
    var nombre: String
    var icono: String
    var color: String
    var fechaInicio: Date
    var fechaFin: Date
    var nota: String = ""
    @Relationship(deleteRule: .nullify, inverse: \GastoVariable.evento)
    var gastos: [GastoVariable] = []

    init(nombre: String, icono: String, color: String, fechaInicio: Date, fechaFin: Date, nota: String = "") {
        self.nombre = nombre
        self.icono = icono
        self.color = color
        self.fechaInicio = fechaInicio
        self.fechaFin = fechaFin
        self.nota = nota
    }

    var total: Double { gastos.reduce(0) { $0 + $1.importe } }

    var dias: Int {
        let cal = Calendar.current
        let d = cal.dateComponents([.day], from: cal.startOfDay(for: fechaInicio),
                                   to: cal.startOfDay(for: fechaFin)).day ?? 0
        return max(d + 1, 1)
    }

    /// ¿La fecha cae dentro del viaje? (días completos)
    func incluye(_ fecha: Date) -> Bool {
        let cal = Calendar.current
        let ini = cal.startOfDay(for: fechaInicio)
        let fin = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: fechaFin)) ?? fechaFin
        return fecha >= ini && fecha < fin
    }

    var rango: String {
        "\(fechaInicio.formatted(date: .abbreviated, time: .omitted)) – \(fechaFin.formatted(date: .abbreviated, time: .omitted))"
    }
}

// MARK: - Ahorro

@Model
final class CuentaAhorro {
    var nombre: String
    var orden: Int
    var nota: String = ""
    @Relationship(deleteRule: .cascade, inverse: \MovimientoAhorro.cuenta)
    var movimientos: [MovimientoAhorro] = []

    init(nombre: String, orden: Int, nota: String = "") {
        self.nombre = nombre
        self.orden = orden
        self.nota = nota
    }

    var saldo: Double { movimientos.reduce(0) { $0 + $1.importe } }
}

@Model
final class MovimientoAhorro {
    var fecha: Date
    var importe: Double          // + aportación, - retirada
    var nota: String
    var desdePrincipal: Bool
    var cuenta: CuentaAhorro?

    init(fecha: Date, importe: Double, nota: String, desdePrincipal: Bool) {
        self.fecha = fecha
        self.importe = importe
        self.nota = nota
        self.desdePrincipal = desdePrincipal
    }
}

// MARK: - Inversiones

enum TipoActivo: String, CaseIterable, Identifiable {
    case accion = "Acciones"
    case etf = "ETF"
    case cripto = "Cripto"

    var id: String { rawValue }

    var icono: String {
        switch self {
        case .accion: return "building.2.fill"
        case .etf: return "square.stack.3d.up.fill"
        case .cripto: return "bitcoinsign.circle.fill"
        }
    }
}

@Model
final class Activo {
    var nombre: String
    var ticker: String
    var tipo: String
    var precioActual: Double
    var precioActualizado: Date
    var idCripto: String = ""        // id de CoinGecko (se averigua solo)
    var precioAuto: Bool = true      // actualizar precio por internet
    @Relationship(deleteRule: .cascade, inverse: \Operacion.activo)
    var operaciones: [Operacion] = []

    init(nombre: String, ticker: String, tipo: TipoActivo, precioActual: Double) {
        self.nombre = nombre
        self.ticker = ticker
        self.tipo = tipo.rawValue
        self.precioActual = precioActual
        self.precioActualizado = .now
    }

    var tipoEnum: TipoActivo { TipoActivo(rawValue: tipo) ?? .accion }

    /// Cantidad y coste (método de coste medio)
    var posicion: Posicion { Calculos.posicion(operaciones) }

    var cantidad: Double { posicion.cantidad }
    var invertido: Double { posicion.coste }
    var costeMedio: Double { cantidad > 0 ? invertido / cantidad : 0 }
    var valorActual: Double { cantidad * precioActual }
    var ganancia: Double { valorActual - invertido }
    var gananciaPct: Double { invertido > 0 ? ganancia / invertido : 0 }
}

struct Posicion {
    let cantidad: Double
    let coste: Double
}

@Model
final class Operacion {
    var fecha: Date
    var esCompra: Bool
    var cantidad: Double
    var precio: Double
    var comision: Double
    var desdePrincipal: Bool
    var activo: Activo?

    init(fecha: Date, esCompra: Bool, cantidad: Double, precio: Double, comision: Double, desdePrincipal: Bool) {
        self.fecha = fecha
        self.esCompra = esCompra
        self.cantidad = cantidad
        self.precio = precio
        self.comision = comision
        self.desdePrincipal = desdePrincipal
    }

    var total: Double { cantidad * precio + (esCompra ? comision : -comision) }
    var efectoPrincipal: Double { esCompra ? -total : total }
}

// MARK: - Configuración

@Model
final class Config {
    var saldoInicial: Double = 0

    init() {}
}

import Foundation
import SwiftData

extension Double {
    var euros: String {
        self.formatted(.currency(code: "EUR").locale(Locale(identifier: "es_ES")))
    }
}

enum Num {
    /// Acepta "1234,56", "1.234,56", "1234.56", "0,00012"
    static func parse(_ s: String) -> Double? {
        var t = s.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "€", with: "")
        if t.isEmpty { return nil }
        if t.contains(",") {
            t = t.replacingOccurrences(of: ".", with: "")
                .replacingOccurrences(of: ",", with: ".")
        }
        return Double(t)
    }

    static func texto(_ d: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 8
        f.usesGroupingSeparator = false
        return f.string(from: NSNumber(value: d)) ?? "\(d)"
    }
}

enum Texto {
    /// Minúsculas y sin tildes, para buscar
    static func norm(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_ES"))
    }
}

enum Mes {
    static func clave(_ fecha: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month], from: fecha)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }

    static func inicio(_ fecha: Date) -> Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: fecha)) ?? fecha
    }

    /// Último instante del mes
    static func fin(_ fecha: Date) -> Date {
        sumar(1, a: inicio(fecha)).addingTimeInterval(-1)
    }

    static func sumar(_ meses: Int, a fecha: Date) -> Date {
        Calendar.current.date(byAdding: .month, value: meses, to: fecha) ?? fecha
    }

    static func mismoMes(_ a: Date, _ b: Date) -> Bool {
        Calendar.current.isDate(a, equalTo: b, toGranularity: .month)
    }

    static func titulo(_ fecha: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.dateFormat = "LLLL yyyy"
        return f.string(from: fecha).capitalized
    }

    /// Hoy si es el mes actual; si no, día 1 del mes elegido
    static func fechaPorDefecto(_ mes: Date) -> Date {
        mismoMes(mes, .now) ? .now : inicio(mes)
    }
}

enum Calculos {
    /// Saldo de la cuenta principal. Solo cuenta movimientos con fecha hasta `hasta` (por defecto, ahora).
    static func saldoPrincipal(saldoInicial: Double,
                               ingresos: [Ingreso],
                               pagos: [PagoFijo],
                               variables: [GastoVariable],
                               movimientos: [MovimientoAhorro],
                               operaciones: [Operacion],
                               hasta: Date = .now) -> Double {
        var s = saldoInicial
        s += ingresos.filter { $0.fecha <= hasta }.reduce(0) { $0 + $1.importe }
        s -= pagos.filter { $0.fechaPago <= hasta }.reduce(0) { $0 + $1.importe }
        s -= variables.filter { $0.fecha <= hasta }.reduce(0) { $0 + $1.importe }
        s -= movimientos.filter { $0.desdePrincipal && $0.fecha <= hasta }.reduce(0) { $0 + $1.importe }
        s += operaciones.filter { $0.desdePrincipal && $0.fecha <= hasta }.reduce(0) { $0 + $1.efectoPrincipal }
        return s
    }

    static func ahorro(_ movimientos: [MovimientoAhorro], hasta: Date = .now) -> Double {
        movimientos.filter { $0.fecha <= hasta }.reduce(0) { $0 + $1.importe }
    }

    /// Cantidad y coste por el método de coste medio
    static func posicion(_ ops: [Operacion]) -> Posicion {
        var cant = 0.0
        var coste = 0.0
        for op in ops.sorted(by: { $0.fecha < $1.fecha }) {
            if op.esCompra {
                cant += op.cantidad
                coste += op.cantidad * op.precio + op.comision
            } else if cant > 0 {
                let prop = min(op.cantidad / cant, 1)
                coste -= coste * prop
                cant -= op.cantidad
            } else {
                cant -= op.cantidad
            }
        }
        return Posicion(cantidad: max(cant, 0), coste: max(coste, 0))
    }

    /// Coste de lo invertido en una fecha (para la evolución histórica)
    static func costeInversiones(_ ops: [Operacion], hasta: Date) -> Double {
        let grupos = Dictionary(grouping: ops.filter { $0.fecha <= hasta },
                                by: { $0.activo?.persistentModelID })
        return grupos.values.reduce(0) { $0 + posicion($1).coste }
    }
}

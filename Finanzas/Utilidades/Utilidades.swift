import Foundation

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

enum Mes {
    static func clave(_ fecha: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month], from: fecha)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }

    static func inicio(_ fecha: Date) -> Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: fecha)) ?? fecha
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
    static func saldoPrincipal(saldoInicial: Double,
                               ingresos: [Ingreso],
                               pagos: [PagoFijo],
                               variables: [GastoVariable],
                               movimientos: [MovimientoAhorro],
                               operaciones: [Operacion]) -> Double {
        var s = saldoInicial
        s += ingresos.reduce(0) { $0 + $1.importe }
        s -= pagos.reduce(0) { $0 + $1.importe }
        s -= variables.reduce(0) { $0 + $1.importe }
        s -= movimientos.filter { $0.desdePrincipal }.reduce(0) { $0 + $1.importe }
        s += operaciones.filter { $0.desdePrincipal }.reduce(0) { $0 + $1.efectoPrincipal }
        return s
    }
}

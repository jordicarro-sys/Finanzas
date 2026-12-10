import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Formato del archivo de copia (JSON)

struct Backup: Codable {
    var version: Int
    var fecha: Date
    var saldoInicial: Double
    var categorias: [CategoriaDTO]
    var ingresos: [IngresoDTO]
    var fijos: [FijoDTO]
    var pagos: [PagoDTO]
    var eventos: [EventoDTO]
    var variables: [VariableDTO]
    var cuentas: [CuentaDTO]
    var movimientos: [MovimientoDTO]
    var activos: [ActivoDTO]
    var operaciones: [OperacionDTO]
}

struct CategoriaDTO: Codable {
    var nombre: String
    var icono: String
    var color: String
    var orden: Int
}

struct IngresoDTO: Codable {
    var fecha: Date
    var tipo: String
    var importe: Double
    var nota: String
}

struct FijoDTO: Codable {
    var id: Int
    var nombre: String
    var importe: Double
    var diaCargo: Int
    var activo: Bool
}

struct PagoDTO: Codable {
    var fijoId: Int?
    var mes: String
    var concepto: String
    var importe: Double
    var fechaPago: Date
}

struct EventoDTO: Codable {
    var id: Int
    var nombre: String
    var icono: String
    var color: String
    var fechaInicio: Date
    var fechaFin: Date
    var nota: String
}

struct VariableDTO: Codable {
    var fecha: Date
    var concepto: String
    var categoria: String
    var importe: Double
    var eventoId: Int?
}

struct CuentaDTO: Codable {
    var id: Int
    var nombre: String
    var orden: Int
    var nota: String
}

struct MovimientoDTO: Codable {
    var cuentaId: Int?
    var fecha: Date
    var importe: Double
    var nota: String
    var desdePrincipal: Bool
}

struct ActivoDTO: Codable {
    var id: Int
    var nombre: String
    var ticker: String
    var tipo: String
    var precioActual: Double
    var precioActualizado: Date
    var idCripto: String
    var precioAuto: Bool
}

struct OperacionDTO: Codable {
    var activoId: Int?
    var fecha: Date
    var esCompra: Bool
    var cantidad: Double
    var precio: Double
    var comision: Double
    var desdePrincipal: Bool
}

// MARK: - Generar / restaurar

enum CopiaSeguridad {

    private static func todos<T: PersistentModel>(_ tipo: T.Type, _ ctx: ModelContext) -> [T] {
        (try? ctx.fetch(FetchDescriptor<T>())) ?? []
    }

    static func generar(_ ctx: ModelContext) throws -> Data {
        let fijos = todos(GastoFijo.self, ctx)
        let eventos = todos(Evento.self, ctx)
        let cuentas = todos(CuentaAhorro.self, ctx)
        let activos = todos(Activo.self, ctx)

        var idFijo: [PersistentIdentifier: Int] = [:]
        for (i, x) in fijos.enumerated() { idFijo[x.persistentModelID] = i }
        var idEvento: [PersistentIdentifier: Int] = [:]
        for (i, x) in eventos.enumerated() { idEvento[x.persistentModelID] = i }
        var idCuenta: [PersistentIdentifier: Int] = [:]
        for (i, x) in cuentas.enumerated() { idCuenta[x.persistentModelID] = i }
        var idActivo: [PersistentIdentifier: Int] = [:]
        for (i, x) in activos.enumerated() { idActivo[x.persistentModelID] = i }

        let dCategorias: [CategoriaDTO] = todos(Categoria.self, ctx).map { c in
            CategoriaDTO(nombre: c.nombre, icono: c.icono, color: c.color, orden: c.orden)
        }
        let dIngresos: [IngresoDTO] = todos(Ingreso.self, ctx).map { x in
            IngresoDTO(fecha: x.fecha, tipo: x.tipo, importe: x.importe, nota: x.nota)
        }
        var dFijos: [FijoDTO] = []
        for (i, f) in fijos.enumerated() {
            dFijos.append(FijoDTO(id: i, nombre: f.nombre, importe: f.importe, diaCargo: f.diaCargo, activo: f.activo))
        }
        var dPagos: [PagoDTO] = []
        for p in todos(PagoFijo.self, ctx) {
            var fid: Int? = nil
            if let g = p.gasto { fid = idFijo[g.persistentModelID] }
            dPagos.append(PagoDTO(fijoId: fid, mes: p.mes, concepto: p.concepto, importe: p.importe, fechaPago: p.fechaPago))
        }
        var dEventos: [EventoDTO] = []
        for (i, e) in eventos.enumerated() {
            dEventos.append(EventoDTO(id: i, nombre: e.nombre, icono: e.icono, color: e.color,
                                      fechaInicio: e.fechaInicio, fechaFin: e.fechaFin, nota: e.nota))
        }
        var dVariables: [VariableDTO] = []
        for g in todos(GastoVariable.self, ctx) {
            var eid: Int? = nil
            if let e = g.evento { eid = idEvento[e.persistentModelID] }
            dVariables.append(VariableDTO(fecha: g.fecha, concepto: g.concepto, categoria: g.categoria,
                                          importe: g.importe, eventoId: eid))
        }
        var dCuentas: [CuentaDTO] = []
        for (i, c) in cuentas.enumerated() {
            dCuentas.append(CuentaDTO(id: i, nombre: c.nombre, orden: c.orden, nota: c.nota))
        }
        var dMovimientos: [MovimientoDTO] = []
        for m in todos(MovimientoAhorro.self, ctx) {
            var cid: Int? = nil
            if let c = m.cuenta { cid = idCuenta[c.persistentModelID] }
            dMovimientos.append(MovimientoDTO(cuentaId: cid, fecha: m.fecha, importe: m.importe,
                                              nota: m.nota, desdePrincipal: m.desdePrincipal))
        }
        var dActivos: [ActivoDTO] = []
        for (i, a) in activos.enumerated() {
            dActivos.append(ActivoDTO(id: i, nombre: a.nombre, ticker: a.ticker, tipo: a.tipo,
                                      precioActual: a.precioActual, precioActualizado: a.precioActualizado,
                                      idCripto: a.idCripto, precioAuto: a.precioAuto))
        }
        var dOperaciones: [OperacionDTO] = []
        for o in todos(Operacion.self, ctx) {
            var aid: Int? = nil
            if let a = o.activo { aid = idActivo[a.persistentModelID] }
            dOperaciones.append(OperacionDTO(activoId: aid, fecha: o.fecha, esCompra: o.esCompra,
                                             cantidad: o.cantidad, precio: o.precio, comision: o.comision,
                                             desdePrincipal: o.desdePrincipal))
        }

        let b = Backup(version: 1,
                       fecha: .now,
                       saldoInicial: todos(Config.self, ctx).first?.saldoInicial ?? 0,
                       categorias: dCategorias,
                       ingresos: dIngresos,
                       fijos: dFijos,
                       pagos: dPagos,
                       eventos: dEventos,
                       variables: dVariables,
                       cuentas: dCuentas,
                       movimientos: dMovimientos,
                       activos: dActivos,
                       operaciones: dOperaciones)

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try enc.encode(b)
    }

    static func leer(_ data: Data) throws -> Backup {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return try dec.decode(Backup.self, from: data)
    }

    /// Borra TODO y carga la copia
    static func restaurar(_ b: Backup, en ctx: ModelContext) throws {
        func borrar<T: PersistentModel>(_ tipo: T.Type) {
            for x in todos(tipo, ctx) { ctx.delete(x) }
        }
        borrar(Operacion.self)
        borrar(Activo.self)
        borrar(MovimientoAhorro.self)
        borrar(CuentaAhorro.self)
        borrar(PagoFijo.self)
        borrar(GastoFijo.self)
        borrar(GastoVariable.self)
        borrar(Evento.self)
        borrar(Ingreso.self)
        borrar(Categoria.self)
        borrar(Config.self)
        try ctx.save()

        let config = Config()
        config.saldoInicial = b.saldoInicial
        ctx.insert(config)

        for c in b.categorias {
            ctx.insert(Categoria(nombre: c.nombre, icono: c.icono, color: c.color, orden: c.orden))
        }
        for i in b.ingresos {
            let x = Ingreso(fecha: i.fecha, tipo: .extra, importe: i.importe, nota: i.nota)
            x.tipo = i.tipo
            ctx.insert(x)
        }

        var fijos: [Int: GastoFijo] = [:]
        for f in b.fijos {
            let x = GastoFijo(nombre: f.nombre, importe: f.importe, diaCargo: f.diaCargo)
            x.activo = f.activo
            ctx.insert(x)
            fijos[f.id] = x
        }
        for p in b.pagos {
            let x = PagoFijo(mes: p.mes, concepto: p.concepto, importe: p.importe, fechaPago: p.fechaPago)
            ctx.insert(x)
            if let id = p.fijoId { x.gasto = fijos[id] }
        }

        var eventos: [Int: Evento] = [:]
        for e in b.eventos {
            let x = Evento(nombre: e.nombre, icono: e.icono, color: e.color,
                           fechaInicio: e.fechaInicio, fechaFin: e.fechaFin, nota: e.nota)
            ctx.insert(x)
            eventos[e.id] = x
        }
        for g in b.variables {
            let x = GastoVariable(fecha: g.fecha, concepto: g.concepto, categoria: g.categoria, importe: g.importe)
            ctx.insert(x)
            if let id = g.eventoId { x.evento = eventos[id] }
        }

        var cuentas: [Int: CuentaAhorro] = [:]
        for c in b.cuentas {
            let x = CuentaAhorro(nombre: c.nombre, orden: c.orden, nota: c.nota)
            ctx.insert(x)
            cuentas[c.id] = x
        }
        for m in b.movimientos {
            let x = MovimientoAhorro(fecha: m.fecha, importe: m.importe, nota: m.nota, desdePrincipal: m.desdePrincipal)
            ctx.insert(x)
            if let id = m.cuentaId { x.cuenta = cuentas[id] }
        }

        var activos: [Int: Activo] = [:]
        for a in b.activos {
            let x = Activo(nombre: a.nombre, ticker: a.ticker, tipo: .accion, precioActual: a.precioActual)
            x.tipo = a.tipo
            x.precioActualizado = a.precioActualizado
            x.idCripto = a.idCripto
            x.precioAuto = a.precioAuto
            ctx.insert(x)
            activos[a.id] = x
        }
        for o in b.operaciones {
            let x = Operacion(fecha: o.fecha, esCompra: o.esCompra, cantidad: o.cantidad,
                              precio: o.precio, comision: o.comision, desdePrincipal: o.desdePrincipal)
            ctx.insert(x)
            if let id = o.activoId { x.activo = activos[id] }
        }

        try ctx.save()
    }
}

// MARK: - Copia automática en una carpeta (iCloud Drive)

enum CopiaICloud {
    static let claveBookmark = "carpetaCopiaBookmark"
    static let claveUltima = "ultimaCopiaAuto"
    static let maxCopias = 30

    static func guardarCarpeta(_ url: URL) throws {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        let data = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        UserDefaults.standard.set(data, forKey: claveBookmark)
    }

    static func quitarCarpeta() {
        UserDefaults.standard.removeObject(forKey: claveBookmark)
    }

    static var carpeta: URL? {
        guard let d = UserDefaults.standard.data(forKey: claveBookmark) else { return nil }
        var caducado = false
        guard let u = try? URL(resolvingBookmarkData: d, options: [], relativeTo: nil,
                               bookmarkDataIsStale: &caducado) else { return nil }
        if caducado { try? guardarCarpeta(u) }
        return u
    }

    static var ultimaCopia: Date? {
        UserDefaults.standard.object(forKey: claveUltima) as? Date
    }

    /// Hace la copia si hay carpeta configurada. Sin `forzar`, como mucho una por hora.
    @discardableResult
    static func copiar(_ ctx: ModelContext, forzar: Bool = false) throws -> Bool {
        guard let dir = carpeta else { return false }
        if !forzar, let u = ultimaCopia, Date().timeIntervalSince(u) < 3600 { return false }

        let data = try CopiaSeguridad.generar(ctx)

        let ok = dir.startAccessingSecurityScopedResource()
        defer { if ok { dir.stopAccessingSecurityScopedResource() } }

        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd_HHmm"
        let destino = dir.appendingPathComponent("Finanzas_\(f.string(from: .now)).json")

        var errorCoord: NSError?
        var errorEscritura: Error?
        NSFileCoordinator().coordinate(writingItemAt: destino, options: .forReplacing, error: &errorCoord) { u in
            do { try data.write(to: u, options: .atomic) } catch { errorEscritura = error }
        }
        if let e = errorCoord { throw e }
        if let e = errorEscritura { throw e }

        UserDefaults.standard.set(Date(), forKey: claveUltima)
        limpiar(dir)
        return true
    }

    private static func limpiar(_ dir: URL) {
        let fm = FileManager.default
        guard let lista = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        let copias = lista
            .filter { $0.lastPathComponent.hasPrefix("Finanzas_") && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        for u in copias.dropFirst(maxCopias) {
            try? fm.removeItem(at: u)
        }
    }

    /// Lee un archivo elegido por el usuario (puede estar en iCloud y no descargado)
    static func leerArchivo(_ url: URL) throws -> Data {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        var datos: Data?
        var errorLectura: Error?
        var errorCoord: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &errorCoord) { u in
            do { datos = try Data(contentsOf: u) } catch { errorLectura = error }
        }
        if let e = errorCoord { throw e }
        if let e = errorLectura { throw e }
        guard let d = datos else { throw CocoaError(.fileReadUnknown) }
        return d
    }
}

// MARK: - Documento para exportar

struct DocumentoCopia: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

import Foundation

/// Precios por internet:
/// - ETF y acciones: Yahoo Finance (símbolo tipo VWCE.DE, IWDA.AS, SAN.MC, AAPL)
/// - Cripto: CoinGecko (símbolo BTC, ETH, SOL…)
enum Precios {
    static let sesion: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 15
        c.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15",
            "Accept": "application/json"
        ]
        return URLSession(configuration: c)
    }()

    static func json(_ url: URL) async throws -> Any {
        let (data, resp) = try await sesion.data(from: url)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 {
            throw URLError(.badServerResponse)
        }
        return try JSONSerialization.jsonObject(with: data)
    }

    // MARK: Yahoo Finance

    static func yahoo(_ simbolo: String) async throws -> (precio: Double, moneda: String) {
        let cod = simbolo.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? simbolo
        guard let url = URL(string: "https://query1.finance.yahoo.com/v8/finance/chart/\(cod)?interval=1d&range=1d") else {
            throw URLError(.badURL)
        }
        let obj = try await json(url)
        guard let raiz = obj as? [String: Any],
              let chart = raiz["chart"] as? [String: Any],
              let res = chart["result"] as? [[String: Any]],
              let meta = res.first?["meta"] as? [String: Any],
              let precio = (meta["regularMarketPrice"] as? NSNumber)?.doubleValue else {
            throw URLError(.cannotParseResponse)
        }
        let moneda = meta["currency"] as? String ?? "EUR"
        return (precio, moneda)
    }

    // MARK: CoinGecko

    static func idCoinGecko(simbolo: String) async throws -> String {
        let q = simbolo.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? simbolo
        guard let url = URL(string: "https://api.coingecko.com/api/v3/search?query=\(q)") else {
            throw URLError(.badURL)
        }
        let obj = try await json(url)
        guard let raiz = obj as? [String: Any],
              let coins = raiz["coins"] as? [[String: Any]] else {
            throw URLError(.cannotParseResponse)
        }
        let s = simbolo.lowercased()
        let mismos = coins.filter { ($0["symbol"] as? String)?.lowercased() == s }
        guard let id = (mismos.first ?? coins.first)?["id"] as? String else {
            throw URLError(.cannotParseResponse)
        }
        return id
    }

    static func cripto(ids: [String]) async throws -> [String: Double] {
        let lista = ids.joined(separator: ",")
        guard let url = URL(string: "https://api.coingecko.com/api/v3/simple/price?ids=\(lista)&vs_currencies=eur") else {
            throw URLError(.badURL)
        }
        let obj = try await json(url)
        guard let raiz = obj as? [String: Any] else { throw URLError(.cannotParseResponse) }
        var r: [String: Double] = [:]
        for (id, v) in raiz {
            if let d = v as? [String: Any], let n = d["eur"] as? NSNumber {
                r[id] = n.doubleValue
            }
        }
        return r
    }
}

enum ActualizadorPrecios {
    /// Actualiza el precio de los activos con precio automático.
    /// Devuelve los nombres de los que no se pudieron actualizar.
    @MainActor
    static func actualizar(_ activos: [Activo]) async -> Set<String> {
        var errores = Set<String>()
        let auto = activos.filter {
            $0.precioAuto && !$0.ticker.trimmingCharacters(in: .whitespaces).isEmpty
        }

        // Cripto
        let criptos = auto.filter { $0.tipoEnum == .cripto }
        for a in criptos where a.idCripto.isEmpty {
            if let id = try? await Precios.idCoinGecko(simbolo: a.ticker.trimmingCharacters(in: .whitespaces)) {
                a.idCripto = id
            }
        }
        let ids = criptos.map { $0.idCripto }.filter { !$0.isEmpty }
        var preciosCripto: [String: Double] = [:]
        if !ids.isEmpty {
            preciosCripto = (try? await Precios.cripto(ids: ids)) ?? [:]
        }
        for a in criptos {
            if let p = preciosCripto[a.idCripto] {
                a.precioActual = p
                a.precioActualizado = .now
            } else {
                errores.insert(a.nombre)
            }
        }

        // ETF y acciones
        var tasas: [String: Double] = [:]
        for a in auto where a.tipoEnum != .cripto {
            do {
                var (p, m) = try await Precios.yahoo(a.ticker.trimmingCharacters(in: .whitespaces))
                if m == "GBp" || m == "GBX" {
                    p /= 100
                    m = "GBP"
                }
                if m != "EUR" {
                    if tasas[m] == nil {
                        tasas[m] = try await Precios.yahoo("\(m)EUR=X").precio
                    }
                    p *= tasas[m] ?? 1
                }
                a.precioActual = p
                a.precioActualizado = .now
            } catch {
                errores.insert(a.nombre)
            }
        }
        return errores
    }
}

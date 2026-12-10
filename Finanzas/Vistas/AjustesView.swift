import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct AjustesView: View {
    enum ModoImport { case carpeta, restaurar }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var configs: [Config]
    @AppStorage("usarFaceID") private var usarFaceID = true

    let saldoCalculado: Double
    @State private var saldoReal = ""

    @State private var nombreCarpeta: String? = CopiaICloud.carpeta?.lastPathComponent
    @State private var ultimaCopia: Date? = CopiaICloud.ultimaCopia
    @State private var modoImport: ModoImport = .carpeta
    @State private var mostrarImport = false
    @State private var mostrarExport = false
    @State private var documento: DocumentoCopia?
    @State private var copiaPendiente: Backup?
    @State private var mensaje: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FilaImporte(titulo: "Saldo según la app", importe: saldoCalculado)
                    CampoImporte(titulo: "Saldo real", texto: $saldoReal)
                    Button("Ajustar saldo") { ajustar() }
                        .disabled(Num.parse(saldoReal) == nil)
                } header: {
                    Text("Cuenta principal")
                } footer: {
                    Text("Pon lo que marca tu banco ahora mismo y la app corregirá la diferencia.")
                }

                Section {
                    Toggle(isOn: $usarFaceID) {
                        Label("Bloquear con Face ID", systemImage: "faceid")
                    }
                } header: {
                    Text("Seguridad")
                } footer: {
                    Text("Pide Face ID (o el código del iPhone) al abrir la app y al volver a ella.")
                }

                Section {
                    HStack {
                        Label("Carpeta", systemImage: "icloud")
                        Spacer()
                        Text(nombreCarpeta ?? "Sin configurar")
                            .foregroundStyle(nombreCarpeta == nil ? Color.orange : Color.secondary)
                    }
                    if let ultimaCopia {
                        HStack {
                            Text("Última copia")
                            Spacer()
                            Text(ultimaCopia.formatted(date: .abbreviated, time: .shortened))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button(nombreCarpeta == nil ? "Elegir carpeta en iCloud Drive…" : "Cambiar carpeta…") {
                        modoImport = .carpeta
                        mostrarImport = true
                    }
                    if nombreCarpeta != nil {
                        Button("Hacer copia ahora") { copiarAhora() }
                        Button("Desactivar copia automática", role: .destructive) {
                            CopiaICloud.quitarCarpeta()
                            nombreCarpeta = nil
                        }
                    }
                } header: {
                    Text("Copia automática")
                } footer: {
                    Text("Al salir de la app se guarda una copia en esa carpeta (como mucho una por hora). Se conservan las últimas \(CopiaICloud.maxCopias). Te recomiendo crear una carpeta «Finanzas» en iCloud Drive.")
                }

                Section {
                    Button {
                        exportar()
                    } label: {
                        Label("Exportar copia…", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        modoImport = .restaurar
                        mostrarImport = true
                    } label: {
                        Label("Restaurar desde copia…", systemImage: "arrow.counterclockwise")
                    }
                } header: {
                    Text("Copia manual")
                } footer: {
                    Text("Restaurar sustituye TODOS los datos actuales por los de la copia.")
                }

                Section("Acerca de") {
                    HStack {
                        Text("Finanzas JCB")
                        Spacer()
                        Text("v1.2").foregroundStyle(.secondary)
                    }
                    Text("Los datos se guardan en este iPhone y, si la activas, en tu copia de iCloud Drive.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
            .fileImporter(isPresented: $mostrarImport,
                          allowedContentTypes: modoImport == .carpeta ? [.folder] : [.json]) { resultado in
                gestionarImport(resultado)
            }
            .fileExporter(isPresented: $mostrarExport,
                          document: documento,
                          contentType: .json,
                          defaultFilename: nombreExport()) { resultado in
                if case .failure(let e) = resultado {
                    mensaje = "No se pudo exportar: \(e.localizedDescription)"
                }
            }
            .confirmationDialog("¿Restaurar esta copia?",
                                isPresented: Binding(get: { copiaPendiente != nil },
                                                     set: { if !$0 { copiaPendiente = nil } }),
                                titleVisibility: .visible,
                                presenting: copiaPendiente) { b in
                Button("Restaurar y sustituir todo", role: .destructive) { restaurar(b) }
            } message: { b in
                Text("Copia del \(b.fecha.formatted(date: .long, time: .shortened)) con \(b.ingresos.count) ingresos, \(b.variables.count) gastos y \(b.operaciones.count) operaciones. Los datos actuales se borrarán.")
            }
            .alert("Copia de seguridad",
                   isPresented: Binding(get: { mensaje != nil }, set: { if !$0 { mensaje = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(mensaje ?? "")
            }
        }
    }

    private func nombreExport() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return "Finanzas_\(f.string(from: .now)).json"
    }

    private func ajustar() {
        guard let real = Num.parse(saldoReal) else { return }
        let config: Config
        if let c = configs.first {
            config = c
        } else {
            config = Config()
            context.insert(config)
        }
        config.saldoInicial += real - saldoCalculado
        try? context.save()
        dismiss()
    }

    private func copiarAhora() {
        do {
            try context.save()
            if try CopiaICloud.copiar(context, forzar: true) {
                ultimaCopia = CopiaICloud.ultimaCopia
                mensaje = "Copia guardada en «\(nombreCarpeta ?? "")»."
            }
        } catch {
            mensaje = "No se pudo guardar la copia: \(error.localizedDescription)"
        }
    }

    private func exportar() {
        do {
            try context.save()
            documento = DocumentoCopia(data: try CopiaSeguridad.generar(context))
            mostrarExport = true
        } catch {
            mensaje = "No se pudo generar la copia: \(error.localizedDescription)"
        }
    }

    private func gestionarImport(_ resultado: Result<URL, Error>) {
        switch resultado {
        case .failure(let e):
            mensaje = e.localizedDescription
        case .success(let url):
            if modoImport == .carpeta {
                do {
                    try CopiaICloud.guardarCarpeta(url)
                    nombreCarpeta = url.lastPathComponent
                    copiarAhora()
                } catch {
                    mensaje = "No se pudo usar esa carpeta: \(error.localizedDescription)"
                }
            } else {
                do {
                    let data = try CopiaICloud.leerArchivo(url)
                    copiaPendiente = try CopiaSeguridad.leer(data)
                } catch {
                    mensaje = "Ese archivo no es una copia válida de Finanzas."
                }
            }
        }
    }

    private func restaurar(_ b: Backup) {
        do {
            try CopiaSeguridad.restaurar(b, en: context)
            mensaje = "Datos restaurados correctamente."
        } catch {
            mensaje = "Error al restaurar: \(error.localizedDescription)"
        }
    }
}

import SwiftUI
import SwiftData

struct SelectorMes: View {
    @Binding var mes: Date

    var body: some View {
        HStack {
            Button { mes = Mes.sumar(-1, a: mes) } label: {
                Image(systemName: "chevron.left").font(.headline)
            }
            Spacer()
            Text(Mes.titulo(mes)).font(.headline)
            Spacer()
            Button { mes = Mes.sumar(1, a: mes) } label: {
                Image(systemName: "chevron.right").font(.headline)
            }
        }
        .buttonStyle(.borderless)
    }
}

struct FilaImporte: View {
    let titulo: String
    var subtitulo: String? = nil
    let importe: Double
    var color: Color = .primary
    var icono: String? = nil

    var body: some View {
        HStack {
            if let icono {
                Image(systemName: icono)
                    .foregroundStyle(color)
                    .frame(width: 28)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo)
                if let subtitulo {
                    Text(subtitulo).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(importe.euros)
                .foregroundStyle(color)
                .monospacedDigit()
        }
    }
}

struct IconoCirculo: View {
    let icono: String
    let color: Color
    var tam: CGFloat = 30

    var body: some View {
        Image(systemName: icono)
            .font(.system(size: tam * 0.48, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: tam, height: tam)
            .background(color, in: Circle())
    }
}

enum Paleta {
    static let nombres = ["rojo", "naranja", "amarillo", "verde", "menta", "azul",
                          "indigo", "morado", "rosa", "marron", "gris", "negro"]

    static func color(_ n: String) -> Color {
        switch n {
        case "rojo": return .red
        case "naranja": return .orange
        case "amarillo": return .yellow
        case "verde": return .green
        case "menta": return .mint
        case "azul": return .blue
        case "indigo": return .indigo
        case "morado": return .purple
        case "rosa": return .pink
        case "marron": return .brown
        case "negro": return .black
        default: return .gray
        }
    }

    static let iconos = [
        "cart.fill", "basket.fill", "bag.fill", "fork.knife", "cup.and.saucer.fill", "wineglass.fill",
        "fuelpump.fill", "car.fill", "bus.fill", "tram.fill", "airplane", "bicycle",
        "house.fill", "bolt.fill", "drop.fill", "flame.fill", "wifi", "phone.fill",
        "tv.fill", "gamecontroller.fill", "film.fill", "music.note", "ticket.fill", "book.fill",
        "graduationcap.fill", "pencil", "tshirt.fill", "scissors", "gift.fill", "heart.fill",
        "cross.case.fill", "pills.fill", "stethoscope", "dumbbell.fill", "tennis.racket", "figure.pool.swim",
        "pawprint.fill", "leaf.fill", "wrench.and.screwdriver.fill", "hammer.fill", "creditcard.fill", "banknote.fill",
        "person.fill", "person.2.fill", "figure.and.child.holdinghands", "bed.double.fill", "sparkles", "tag.fill",
        "doc.text.fill", "shield.fill", "umbrella.fill", "sun.max.fill", "cloud.fill", "ellipsis.circle.fill"
    ]
}

struct CampoImporte: View {
    var titulo: String = "Importe"
    @Binding var texto: String
    var sufijo: String = "€"

    var body: some View {
        HStack {
            Text(titulo)
            Spacer()
            TextField("0,00", text: $texto)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
            if !sufijo.isEmpty {
                Text(sufijo).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Confirmación al borrar

struct BorradoPendiente: Identifiable {
    let id = UUID()
    let items: [any PersistentModel]
    let mensaje: String
}

struct ConfirmarBorrado: ViewModifier {
    @Binding var pendiente: BorradoPendiente?
    let context: ModelContext

    func body(content: Content) -> some View {
        content.confirmationDialog("¿Eliminar?",
                                   isPresented: Binding(get: { pendiente != nil },
                                                        set: { if !$0 { pendiente = nil } }),
                                   titleVisibility: .visible,
                                   presenting: pendiente) { p in
            Button(p.items.count > 1 ? "Eliminar \(p.items.count) elementos" : "Eliminar",
                   role: .destructive) {
                for item in p.items {
                    context.delete(item)
                }
                try? context.save()
            }
        } message: { p in
            Text(p.mensaje)
        }
    }
}

extension View {
    func confirmarBorrado(_ pendiente: Binding<BorradoPendiente?>, context: ModelContext) -> some View {
        modifier(ConfirmarBorrado(pendiente: pendiente, context: context))
    }
}

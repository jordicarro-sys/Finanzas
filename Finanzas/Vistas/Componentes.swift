import SwiftUI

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

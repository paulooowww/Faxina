import SwiftUI
import UIKit
import Photos

struct DeslizarView: View {
    @State private var fila: [PHAsset] = []
    @State private var indice = 0
    @State private var apagar: [PHAsset] = []
    @State private var historico: [Bool] = []   // true = marcada para apagar
    @State private var arrasto: CGFloat = 0
    @State private var aviso = "Carregando…"

    var body: some View {
        VStack(spacing: 16) {
            if indice < fila.count {
                Text("\(fila.count - indice) restantes. Direita apaga, esquerda mantém.").font(.footnote)
                FotoGrande(item: fila[indice])
                    .id(fila[indice].localIdentifier)
                    .overlay(alignment: .top) {
                        if abs(arrasto) > 40 {
                            Text(arrasto > 0 ? "APAGAR" : "MANTER").font(.title.bold())
                                .foregroundStyle(arrasto > 0 ? Color.red : Color.green)
                                .padding().background(.thinMaterial, in: Capsule())
                        }
                    }
                    .offset(x: arrasto)
                    .rotationEffect(.degrees(Double(arrasto / 25)))
                    .contentShape(Rectangle())
                    .gesture(DragGesture()
                        .onChanged { arrasto = $0.translation.width }
                        .onEnded { v in
                            // a próxima foto já aparece no centro
                            if abs(v.translation.width) > 100 {
                                decidir(v.translation.width > 0)
                                arrasto = 0
                            } else {
                                withAnimation { arrasto = 0 }
                            }
                        })
                HStack {
                    Button("Manter") { decidir(false) }
                    Spacer()
                    Button("Apagar", role: .destructive) { decidir(true) }
                }.buttonStyle(.bordered).controlSize(.large)
            } else {
                Spacer()
                Text(aviso).multilineTextAlignment(.center)
                Spacer()
            }
            Button("Desfazer") { desfazer() }.disabled(historico.isEmpty)
            if !apagar.isEmpty {
                Button("Confirmar: apagar \(apagar.count)", role: .destructive) { Task { await confirmar() } }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .navigationTitle("Deslizar")
        .task { await carregar() }
    }

    private func decidir(_ excluir: Bool) {
        guard indice < fila.count else { return }
        if excluir { apagar.append(fila[indice]) }
        historico.append(excluir)
        indice += 1
    }

    private func desfazer() {
        guard let ultima = historico.popLast() else { return }
        if ultima { apagar.removeLast() }
        indice -= 1
    }

    private func carregar() async {
        guard fila.isEmpty else { return }
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard status == .authorized || status == .limited else {
            aviso = "Libere as fotos em Ajustes > Faxina."
            return
        }
        let opcoes = PHFetchOptions()
        opcoes.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        var itens: [PHAsset] = []
        PHAsset.fetchAssets(with: .image, options: opcoes).enumerateObjects { a, _, _ in itens.append(a) }
        fila = itens
        aviso = "Fim das fotos. Confirme a exclusão abaixo, se houver."
    }

    private func confirmar() async {
        do {
            try await Fotos.apagar(apagar)
            let apagadas = Set(apagar.map(\.localIdentifier))
            // reposiciona a fila sem as fotos apagadas
            let vistas = fila.prefix(indice).filter { !apagadas.contains($0.localIdentifier) }.count
            fila.removeAll { apagadas.contains($0.localIdentifier) }
            indice = vistas
            apagar = []
            historico = []
        } catch { } // cancelado: nada é perdido
    }
}

struct FotoGrande: View {
    let item: PHAsset
    @State private var imagem: UIImage?

    var body: some View {
        ZStack {
            Color.clear
            if let imagem { Image(uiImage: imagem).resizable().scaledToFit() } else { ProgressView() }
        }
        .onAppear {
            let o = PHImageRequestOptions()
            o.isNetworkAccessAllowed = true // baixa do iCloud se precisar
            o.deliveryMode = .opportunistic
            PHImageManager.default().requestImage(for: item, targetSize: CGSize(width: 1200, height: 1200), contentMode: .aspectFit, options: o) { @Sendable img, _ in
                Task { @MainActor in if let img { imagem = img } }
            }
        }
    }
}

import SwiftUI
import Photos

struct LimpezaView: View {
    let categoria: Categoria
    @State private var itens: [PHAsset] = []
    @State private var marcados = Set<String>()
    @State private var carregando = true
    @State private var semAcesso = false

    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 2) {
                ForEach(itens, id: \.localIdentifier) { item in
                    Button { alternar(item.localIdentifier) } label: {
                        Miniatura(item: item)
                            .overlay(alignment: .topTrailing) {
                                Image(systemName: marcados.contains(item.localIdentifier) ? "checkmark.circle.fill" : "circle")
                                    .font(.title2).foregroundStyle(.white, .teal).shadow(radius: 2).padding(4)
                            }
                    }
                }
            }
        }
        .overlay {
            if carregando { ProgressView("Analisando…") }
            else if semAcesso { ContentUnavailableView("Sem acesso às fotos", systemImage: "lock", description: Text("Libere em Ajustes > Faxina > Fotos.")) }
            else if itens.isEmpty { ContentUnavailableView("Nada para limpar", systemImage: "sparkles") }
        }
        .navigationTitle(categoria.titulo)
        .toolbar {
            Button(marcados.count == itens.count ? "Desmarcar" : "Marcar tudo") {
                marcados = marcados.count == itens.count ? [] : Set(itens.map(\.localIdentifier))
            }.disabled(itens.isEmpty)
        }
        .safeAreaInset(edge: .bottom) {
            if !marcados.isEmpty {
                Button("Apagar \(marcados.count) itens", role: .destructive) { Task { await apagar() } }
                    .buttonStyle(.borderedProminent).controlSize(.large).padding()
            }
        }
        .task { await carregar() }
    }

    private func alternar(_ id: String) {
        if marcados.remove(id) == nil { marcados.insert(id) }
    }

    private func carregar() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        semAcesso = !(status == .authorized || status == .limited)
        if !semAcesso { itens = await Fotos.buscar(categoria) }
        carregando = false
    }

    private func apagar() async {
        let alvo = itens.filter { marcados.contains($0.localIdentifier) }
        do { // o iOS pede confirmação antes de apagar
            try await Fotos.apagar(alvo)
            itens.removeAll { marcados.contains($0.localIdentifier) }
            marcados = []
        } catch { } // cancelado: mantém a seleção
    }
}

struct Miniatura: View {
    let item: PHAsset
    @State private var imagem: UIImage?

    var body: some View {
        Color.gray.opacity(0.2)
            .aspectRatio(1, contentMode: .fit)
            .overlay { if let imagem { Image(uiImage: imagem).resizable().scaledToFill() } }
            .clipped()
            .contentShape(Rectangle())
            .onAppear {
                PHImageManager.default().requestImage(for: item, targetSize: CGSize(width: 300, height: 300), contentMode: .aspectFill, options: nil) { @Sendable img, _ in
                    Task { @MainActor in imagem = img }
                }
            }
    }
}

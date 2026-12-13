import Photos
import CryptoKit

enum Categoria: String, CaseIterable, Identifiable {
    case capturas, videos, cameraLenta, live, panoramas, duplicadas
    var id: Self { self }
    var titulo: String {
        switch self {
        case .capturas: "Capturas de tela"
        case .videos: "Vídeos longos"
        case .duplicadas: "Fotos duplicadas"
        case .cameraLenta: "Vídeos em câmera lenta"
        case .live: "Live Photos"
        case .panoramas: "Panorâmicas"
        }
    }
    var icone: String {
        switch self {
        case .capturas: "camera.viewfinder"
        case .videos: "video"
        case .duplicadas: "square.on.square"
        case .cameraLenta: "slowmo"
        case .live: "livephoto"
        case .panoramas: "pano"
        }
    }
}

enum Fotos {
    static func buscar(_ categoria: Categoria) async -> [PHAsset] {
        let opcoes = PHFetchOptions()
        let video = categoria == .videos || categoria == .cameraLenta
        opcoes.sortDescriptors = [NSSortDescriptor(key: video ? "duration" : "creationDate", ascending: false)]
        let tipo: PHAssetMediaType = video ? .video : .image
        let resultado = PHAsset.fetchAssets(with: tipo, options: opcoes)
        var itens: [PHAsset] = []
        resultado.enumerateObjects { a, _, _ in itens.append(a) }
        switch categoria {
        case .videos: return itens
        case .cameraLenta: return itens.filter { $0.mediaSubtypes.contains(.videoHighFrameRate) }
        case .live: return itens.filter { $0.mediaSubtypes.contains(.photoLive) }
        case .panoramas: return itens.filter { $0.mediaSubtypes.contains(.photoPanorama) }
        case .capturas: return itens.filter { $0.mediaSubtypes.contains(.photoScreenshot) }
        case .duplicadas: return await duplicadas(itens)
        }
    }

    // Compara o conteúdo apenas de fotos com as mesmas dimensões.
    // Devolve só as cópias extras: uma de cada grupo é sempre mantida.
    private static func duplicadas(_ fotos: [PHAsset]) async -> [PHAsset] {
        let grupos = Dictionary(grouping: fotos) { "\($0.pixelWidth)x\($0.pixelHeight)" }
        var extras: [PHAsset] = []
        for grupo in grupos.values where grupo.count > 1 {
            var vistos = Set<String>()
            // favoritas primeiro, para serem as mantidas
            for foto in grupo.sorted(by: { $0.isFavorite && !$1.isFavorite }) {
                if Task.isCancelled { return [] }
                guard let h = await hash(foto) else { continue }
                if !vistos.insert(h).inserted && !foto.isFavorite { extras.append(foto) }
            }
        }
        return extras
    }

    private static func hash(_ foto: PHAsset) async -> String? {
        await withCheckedContinuation { c in
            let o = PHImageRequestOptions()
            o.deliveryMode = .highQualityFormat
            o.isNetworkAccessAllowed = false // não baixa nada do iCloud
            PHImageManager.default().requestImageDataAndOrientation(for: foto, options: o) { @Sendable dados, _, _, _ in
                c.resume(returning: dados.map { SHA256.hash(data: $0).description })
            }
        }
    }

    static func apagar(_ itens: [PHAsset]) async throws {
        try await PHPhotoLibrary.shared().performChanges { @Sendable in
            PHAssetChangeRequest.deleteAssets(itens as NSArray)
        }
    }
}

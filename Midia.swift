import SwiftUI
import UIKit
import AVFoundation
import Combine

@MainActor
final class Gravador: ObservableObject {
    @Published var status = "Toque em um Mic, fale por 3 segundos e ouça."
    private var gravador: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var ocupado = false

    func testar(_ indice: Int) async {
        guard !ocupado else { return }
        ocupado = true
        defer { ocupado = false }
        guard await AVAudioApplication.requestRecordPermission() else {
            status = "Libere o microfone em Ajustes > Faxina."
            return
        }
        do {
            let sessao = AVAudioSession.sharedInstance()
            try sessao.setCategory(.playAndRecord, options: .defaultToSpeaker)
            try sessao.setAllowHapticsAndSystemSoundsDuringRecording(true)
            try sessao.setActive(true)
            // escolhe qual microfone embutido vai gravar
            let fontes = sessao.availableInputs?.first { $0.portType == .builtInMic }?.dataSources ?? []
            guard indice < fontes.count else { status = "Microfone não encontrado."; return }
            try sessao.availableInputs?.first { $0.portType == .builtInMic }?.setPreferredDataSource(fontes[indice])
            try sessao.setPreferredInput(sessao.availableInputs?.first { $0.portType == .builtInMic })
            let nome = fontes[indice].dataSourceName
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("teste.m4a")
            gravador = try AVAudioRecorder(url: url, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1])
            status = "Gravando (\(nome))…"
            gravador?.record()
            try await Task.sleep(for: .seconds(3))
            gravador?.stop()
            player = try AVAudioPlayer(contentsOf: url)
            player?.play()
            status = "Reproduzindo (\(nome)). Saiu claro?"
        } catch { status = "Não foi possível gravar." }
    }
}

struct Camera: View {
    @Environment(\.dismiss) private var fechar
    @State private var sessao = AVCaptureSession()
    @State private var aviso = "Escolha uma câmera"
    private let lentes: [(String, AVCaptureDevice.DeviceType, AVCaptureDevice.Position)] = [
        ("Traseira 1x", .builtInWideAngleCamera, .back),
        ("Traseira 0,5x", .builtInUltraWideCamera, .back),
        ("Frontal", .builtInWideAngleCamera, .front)
    ]

    var body: some View {
        VStack {
            Previa(sessao: sessao)
            Text(aviso)
            HStack {
                ForEach(lentes, id: \.0) { lente in
                    Button(lente.0) { Task { await usar(lente) } }
                }
            }.buttonStyle(.bordered)
            Button("Fechar") { fechar() }.padding()
        }
        .task { await usar(lentes[0]) }
        .onDisappear { sessao.stopRunning() }
    }

    private func usar(_ lente: (String, AVCaptureDevice.DeviceType, AVCaptureDevice.Position)) async {
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            aviso = "Libere a câmera em Ajustes > Faxina."
            return
        }
        guard let camera = AVCaptureDevice.default(lente.1, for: .video, position: lente.2),
              let entrada = try? AVCaptureDeviceInput(device: camera) else {
            aviso = "\(lente.0): não encontrada"
            return
        }
        sessao.beginConfiguration()
        sessao.inputs.forEach { sessao.removeInput($0) }
        if sessao.canAddInput(entrada) { sessao.addInput(entrada) }
        sessao.commitConfiguration()
        aviso = lente.0
        let s = sessao
        DispatchQueue.global().async { @Sendable in if !s.isRunning { s.startRunning() } }
    }
}

struct Previa: UIViewRepresentable {
    let sessao: AVCaptureSession
    final class Tela: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    }
    func makeUIView(context: Context) -> Tela {
        let tela = Tela()
        (tela.layer as! AVCaptureVideoPreviewLayer).session = sessao
        return tela
    }
    func updateUIView(_ tela: Tela, context: Context) {}
}

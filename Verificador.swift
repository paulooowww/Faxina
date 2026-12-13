import SwiftUI
import UIKit
import AVFoundation
import AudioToolbox
import CoreMotion
import Combine
import LocalAuthentication

struct VerificadorView: View {
    @State private var resultados: [String: Bool] = [:]
    @State private var lanterna = false
    @State private var movimento = "Toque em Iniciar e mexa o iPhone"
    @State private var proximidade = false
    @State private var toque = false
    @State private var dicaFace = "Olhe para o iPhone."
    @State private var camera = false
    @State private var volume = "Aperte aumentar e diminuir volume."
    @StateObject private var gravador = Gravador()
    private let sensor = CMMotionManager()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("\(resultados.values.filter { $0 }.count) OK, \(resultados.values.filter { !$0 }.count) com falha, de 12 testes").bold()
                }
                basicos
                avancados
            }
            .onAppear { try? AVAudioSession.sharedInstance().setActive(true) }
            .onReceive(AVAudioSession.sharedInstance().publisher(for: \.outputVolume).receive(on: DispatchQueue.main)) { v in
                volume = "Volume atual: \(Int((v * 100).rounded()))%"
            }
            .fullScreenCover(isPresented: $camera) { Camera().ignoresSafeArea() }
            .navigationTitle("Verificar")
            .fullScreenCover(isPresented: $toque) {
                TesteToque { resultados["Toque da tela"] = $0 }
            }
            .onDisappear {
                ligarLanterna(false)
                sensor.stopAccelerometerUpdates()
                UIDevice.current.isProximityMonitoringEnabled = false
                proximidade = false
            }
        }
    }

    @ViewBuilder private var basicos: some View {
                teste("Toque da tela", "Passe o dedo por todos os quadrados.", manual: false) {
                    Button("Iniciar") { toque = true }
                }
                teste("Alto-falante", "Tire do modo silencioso. Ouviu o som?") {
                    Button("Tocar som") { AudioServicesPlaySystemSound(1005) }
                }
                teste("Vibração", "O iPhone vibrou?") {
                    Button("Vibrar") { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
                }
                teste("Lanterna", "A luz acendeu?") {
                    Button(lanterna ? "Apagar" : "Acender") { ligarLanterna(!lanterna) }
                }
                teste("Acelerômetro", movimento) {
                    Button("Iniciar") { medir() }
                }
                teste("Proximidade", "Cubra o topo da tela. Ela apagou?") {
                    Button(proximidade ? "Parar" : "Iniciar") {
                        proximidade.toggle()
                        UIDevice.current.isProximityMonitoringEnabled = proximidade
                    }
                }
                teste("Face ID", dicaFace) {
                    Button("Testar") { Task { await faceID() } }
                }
    }

    @ViewBuilder private var avancados: some View {
                teste("Microfone", gravador.status) {
                    HStack {
                        ForEach(0..<3, id: \.self) { i in
                            Button("Mic \(i + 1)") { Task { await gravador.testar(i) } }
                        }
                    }
                }
                teste("Câmeras", "Teste as duas traseiras e a frontal. Imagem e foco bons?") {
                    Button("Abrir câmera") { camera = true }
                }
                teste("Botões de volume", volume) {
                    Text("O número acima deve subir e descer.").font(.footnote)
                }
                teste("Botão lateral", "Aperte para bloquear e de novo para acender. Funcionou?") {
                    EmptyView()
                }
                teste("Chave silenciosa", "Mova a chave na lateral. Apareceu o aviso ou vibrou?") {
                    EmptyView()
                }
    }

    private func teste(_ nome: String, _ dica: String, manual: Bool = true, @ViewBuilder acao: () -> some View) -> some View {
        Section(nome) {
            Text(dica).font(.footnote)
            acao().buttonStyle(.borderless)
            if manual {
                HStack {
                    Button("Funcionou") { resultados[nome] = true }
                    Spacer()
                    Button("Falhou", role: .destructive) { resultados[nome] = false }
                }.buttonStyle(.borderless)
            }
            if let ok = resultados[nome] {
                Label(ok ? "OK" : "Com falha", systemImage: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(ok ? .green : .red)
            }
        }
    }

    private func ligarLanterna(_ ligar: Bool) {
        guard let camera = AVCaptureDevice.default(for: .video), camera.hasTorch,
              (try? camera.lockForConfiguration()) != nil else { return }
        camera.torchMode = ligar ? .on : .off
        camera.unlockForConfiguration()
        lanterna = ligar
    }

    private func medir() {
        guard sensor.isAccelerometerAvailable else { movimento = "Indisponível"; return }
        sensor.accelerometerUpdateInterval = 0.2
        sensor.startAccelerometerUpdates(to: .main) { @Sendable dados, _ in
            guard let a = dados?.acceleration else { return }
            let texto = String(format: "x %.2f  y %.2f  z %.2f. Os números mudam?", a.x, a.y, a.z)
            Task { @MainActor in movimento = texto }
        }
    }

    private func faceID() async {
        let contexto = LAContext()
        var erro: NSError?
        guard contexto.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &erro) else {
            dicaFace = "Face ID indisponível: confira se está configurado e permitido nos Ajustes."
            return
        }
        let ok = try? await contexto.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Testar o Face ID")
        if ok == true { resultados["Face ID"] = true }
    }
}

struct TesteToque: View {
    let fim: (Bool) -> Void
    @Environment(\.dismiss) private var fechar
    @State private var tocados = Set<Int>()
    private let colunas = 6, linhas = 12

    var body: some View {
        VStack {
        GeometryReader { g in
            let l = g.size.width / CGFloat(colunas), a = g.size.height / CGFloat(linhas)
            Canvas { c, _ in
                for i in 0..<(colunas * linhas) {
                    let r = CGRect(x: CGFloat(i % colunas) * l, y: CGFloat(i / colunas) * a, width: l - 2, height: a - 2)
                    c.fill(Path(r), with: .color(tocados.contains(i) ? .green : .gray))
                }
            }
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let x = Int(v.location.x / l), y = Int(v.location.y / a)
                guard (0..<colunas).contains(x), (0..<linhas).contains(y) else { return }
                tocados.insert(y * colunas + x)
                if tocados.count == colunas * linhas { fim(true); fechar() }
            })
        }
        Button("Encerrar: há áreas que não respondem") { fim(false); fechar() }
            .buttonStyle(.borderedProminent)
        }
    }
}

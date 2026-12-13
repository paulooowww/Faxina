import SwiftUI
import UIKit
import Network
import AudioToolbox

struct SaudeView: View {
    // O iOS não informa a saúde da bateria a apps: o usuário anota o valor dos Ajustes
    @AppStorage("saudeBateria") private var saude = 0
    @AppStorage("saudeData") private var data = ""
    @State private var rede = "Verificando…"
    @State private var velocidade = "Não testada"
    @State private var testando = false
    @State private var telaTeste = false
    @State private var agora = Date()
    private let monitor = NWPathMonitor()

    var body: some View {
        NavigationStack {
            List {
                Section("Nota do aparelho") {
                    Gauge(value: Double(nota.0), in: 0...100) { Text("Nota") } currentValueLabel: { Text("\(nota.0)") }
                        .gaugeStyle(.accessoryCircular).tint(nota.0 > 70 ? .green : .orange)
                    ForEach(nota.1, id: \.self) { Text($0) }
                }
                Section("Bateria") {
                    LabeledContent("Situação", value: situacao)
                    Stepper(saude == 0 ? "Saúde: não anotada" : "Saúde: \(saude)%", value: Binding(
                        get: { saude },
                        set: { saude = $0; data = Date.now.formatted(date: .numeric, time: .omitted) }
                    ), in: 0...100)
                    if !data.isEmpty { Text("Anotada em \(data)").font(.footnote) }
                    Text("Copie o valor de Ajustes > Bateria. A Apple não permite que apps leiam esse dado.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Sistema") {
                    LabeledContent("iOS", value: UIDevice.current.systemVersion)
                    LabeledContent("Núcleos ativos", value: "\(ProcessInfo.processInfo.activeProcessorCount)")
                    LabeledContent("Ligado há", value: "\(Int(ProcessInfo.processInfo.systemUptime / 3600)) h (sem contar repouso)")
                    LabeledContent("Rede", value: rede)
                }
                Section("Testes") {
                    LabeledContent("Download", value: velocidade)
                    Button("Testar internet (usa 10 MB)") { Task { await testar() } }.disabled(testando)
                    Button("Testar tela") { telaTeste = true }
                    Button("Testar vibração") { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
                }
            }
            .navigationTitle("Saúde")
            .refreshable { agora = Date() }
            .fullScreenCover(isPresented: $telaTeste) { TesteTela() }
            .onAppear {
                agora = Date()
                UIDevice.current.isBatteryMonitoringEnabled = true
                monitor.pathUpdateHandler = { @Sendable caminho in
                    let texto = caminho.status != .satisfied ? "Sem conexão" : caminho.usesInterfaceType(.wifi) ? "Wi-Fi" : "Dados móveis"
                    Task { @MainActor in rede = texto }
                }
                if monitor.queue == nil { monitor.start(queue: .global()) }
            }
        }
    }

    private var situacao: String {
        switch UIDevice.current.batteryState {
        case .charging: "Carregando"
        case .full: "Carregada"
        case .unplugged: "Na bateria"
        default: "Desconhecida"
        }
    }

    private var nota: (Int, [String]) {
        _ = agora
        var pontos = 100
        var avisos: [String] = []
        let v = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        if let livre = v?.volumeAvailableCapacityForImportantUsage, livre < 10_000_000_000 {
            pontos -= 30; avisos.append("Pouco espaço livre: faça uma limpeza.")
        }
        if ProcessInfo.processInfo.thermalState.rawValue >= 2 {
            pontos -= 25; avisos.append("Aparelho quente: deixe esfriar.")
        }
        if saude > 0 && saude < 80 {
            pontos -= 30; avisos.append("Bateria desgastada: considere trocar.")
        }
        if avisos.isEmpty { avisos = ["Nenhum problema nos itens verificados."] }
        return (pontos, avisos)
    }

    private func testar() async {
        testando = true
        defer { testando = false }
        velocidade = "Testando…"
        let url = URL(string: "https://speed.cloudflare.com/__down?bytes=10000000")!
        let inicio = Date()
        do {
            let (dados, _) = try await URLSession.shared.data(for: URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData))
            let mbps = Double(dados.count) * 8 / Date().timeIntervalSince(inicio) / 1_000_000
            velocidade = String(format: "%.1f Mbps", mbps)
        } catch { velocidade = "Falhou" }
    }
}

struct TesteTela: View {
    @Environment(\.dismiss) private var fechar
    @State private var i = 0
    private let cores: [Color] = [.red, .green, .blue, .white, .black]

    var body: some View {
        cores[i].ignoresSafeArea()
            .statusBarHidden()
            .onTapGesture { if i < cores.count - 1 { i += 1 } else { fechar() } }
    }
}

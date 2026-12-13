import SwiftUI
import UIKit

@main
struct FaxinaApp: App {
    var body: some Scene { WindowGroup {
            TabView {
                PainelView().tabItem { Label("Limpeza", systemImage: "sparkles") }
                SaudeView().tabItem { Label("Saúde", systemImage: "heart.text.square") }
                VerificadorView().tabItem { Label("Verificar", systemImage: "checkmark.shield") }
            }
        } }
}

struct PainelView: View {
    @Environment(\.scenePhase) private var fase
    @State private var total: Int64 = 0
    @State private var livre: Int64 = 0
    @State private var bateria: Float = -1
    @State private var termico = ProcessInfo.processInfo.thermalState

    var body: some View {
        NavigationStack {
            List {
                Section("Armazenamento") {
                    Text("\(formatar(livre)) livres").font(.largeTitle.bold())
                    ProgressView(value: Double(max(total - livre, 0)), total: Double(max(total, 1)))
                        .tint(Double(livre) < Double(total) * 0.1 ? .red : .teal)
                    Text("de \(formatar(total)) no total").foregroundStyle(.secondary)
                }
                Section("Liberar espaço") {
                    NavigationLink { DeslizarView() } label: {
                        Label("Deslizar para limpar", systemImage: "hand.draw")
                    }
                    ForEach(Categoria.allCases) { c in
                        NavigationLink { LimpezaView(categoria: c) } label: {
                            Label(c.titulo, systemImage: c.icone)
                        }
                    }
                }
                Section("Desempenho") {
                    LabeledContent("Temperatura", value: textoTermico)
                    LabeledContent("Bateria", value: bateria < 0 ? "Indisponível" : "\(Int((bateria * 100).rounded()))%")
                    LabeledContent("Pouca Energia", value: ProcessInfo.processInfo.isLowPowerModeEnabled ? "Ligado" : "Desligado")
                    LabeledContent("Memória RAM", value: ByteCountFormatter.string(fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory), countStyle: .memory))
                }
                Section("Dicas") {
                    Text("Em Ajustes > Geral > Armazenamento do iPhone, desinstale apps que você não usa.")
                    Text("Depois de limpar, esvazie o álbum Apagados no app Fotos para liberar o espaço na hora.")
                }
            }
            .navigationTitle("Faxina")
            .refreshable { atualizar() }
            .onAppear { atualizar() }
            .onChange(of: fase) { atualizar() }
        }
    }

    private var textoTermico: String {
        switch termico {
        case .nominal: "Normal"
        case .fair: "Levemente aquecido"
        case .serious: "Quente: feche jogos e câmera"
        case .critical: "Crítica: deixe o iPhone esfriar"
        @unknown default: "Desconhecida"
        }
    }

    private func formatar(_ b: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: b, countStyle: .file)
    }

    private func atualizar() {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        let v = try? url.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
        total = Int64(v?.volumeTotalCapacity ?? 0)
        livre = v?.volumeAvailableCapacityForImportantUsage ?? 0
        UIDevice.current.isBatteryMonitoringEnabled = true
        bateria = UIDevice.current.batteryLevel
        termico = ProcessInfo.processInfo.thermalState
    }
}

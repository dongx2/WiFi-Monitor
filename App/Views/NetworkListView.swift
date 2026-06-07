import SwiftUI

struct NetworkListView: View {
    let networks: [WiFiNetwork]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("附近网络 (\(networks.count))", systemImage: "list.bullet.rectangle")
                .font(.headline)
            
            if networks.isEmpty {
                Text("扫描中...")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 16)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        // Header
                        HStack {
                            Text("BSSID").frame(width: 160, alignment: .leading)
                            Text("频段").frame(width: 60, alignment: .leading)
                            Text("信道").frame(width: 40, alignment: .leading)
                            Text("信号").frame(width: 80, alignment: .leading)
                            Spacer()
                        }
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.secondary.opacity(0.08))
                        .cornerRadius(6)
                        
                        ForEach(networks) { net in
                            NetworkRow(network: net)
                            Divider().opacity(0.3)
                        }
                    }
                }
                .frame(maxHeight: 300)
            }
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.2)))
    }
}

struct NetworkRow: View {
    let network: WiFiNetwork
    
    var body: some View {
        HStack(spacing: 0) {
            Text(network.bssid)
                .font(.system(.caption, design: .monospaced))
                .frame(width: 160, alignment: .leading)
            
            Text(network.band)
                .font(.caption2)
                .foregroundColor(network.band == "2.4GHz" ? .orange : .blue)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(network.band == "2.4GHz" ? Color.orange.opacity(0.12) : Color.blue.opacity(0.12))
                .cornerRadius(4)
                .frame(width: 60, alignment: .leading)
            
            Text("\(network.channel)")
                .font(.system(.caption, design: .rounded))
                .fontWeight(.medium)
                .frame(width: 40, alignment: .leading)
            
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(signalColor)
                    .frame(width: signalWidth, height: 5)
                Text("\(network.rssi) dBm")
                    .font(.caption2)
                    .foregroundColor(signalColor)
            }
            .frame(width: 85, alignment: .leading)
            
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
    
    private var signalColor: Color {
        switch network.rssi {
        case ..<(-80): return .red
        case ..<(-65): return .orange
        case ..<(-50): return .blue
        default: return .green
        }
    }
    
    private var signalWidth: CGFloat {
        let pct = min(1.0, max(0.1, Double(100 + network.rssi) / 50.0))
        return CGFloat(pct * 40)
    }
}

import SwiftUI

struct ChannelChartView: View {
    let band: String
    let networks: [WiFiNetwork]
    let channels: [Int]
    
    private var channelCounts: [Int: Int] {
        var counts: [Int: Int] = [:]
        for n in networks { counts[n.channel, default: 0] += 1 }
        return counts
    }
    
    private var maxCount: Int {
        max(channelCounts.values.max() ?? 0, 1)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: band == "2.4GHz" ? "antenna.radiowaves.left.and.right" : "wave.3.right")
                    .foregroundColor(band == "2.4GHz" ? .orange : .blue)
                Text("\(band) 频段")
                    .font(.headline)
                Spacer()
                Text("\(networks.count) 个网络")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.15))
                    .cornerRadius(4)
            }
            
            // DFS warning for 5GHz
            if band == "5GHz" {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 9))
                        .foregroundColor(.orange)
                    Text("信道 52-64 和 100-144 为 DFS 信道，可能因雷达检测而强制跳频")
                        .font(.system(size: 9))
                        .foregroundColor(.orange.opacity(0.8))
                }
                .padding(.vertical, 2)
            }
            
            // Chart
            GeometryReader { geo in
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(channels, id: \.self) { ch in
                        let count = channelCounts[ch] ?? 0
                        let height = maxCount > 0 ? CGFloat(count) / CGFloat(maxCount) * geo.size.height : 0
                        let color = barColor(count: count)
                        let isDFS = band == "5GHz" && DFSInfo.isDFS(ch)
                        
                        VStack(spacing: 2) {
                            if count > 0 {
                                Text("\(count)")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundColor(color)
                            }
                            ZStack(alignment: .bottom) {
                                // DFS warning background
                                if isDFS {
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(Color.orange.opacity(0.15))
                                        .frame(height: geo.size.height)
                                }
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(count > 0 ? color : Color.secondary.opacity(0.15))
                                    .frame(height: max(height, 2))
                            }
                            HStack(spacing: 1) {
                                Text("\(ch)")
                                    .font(.system(size: 9))
                                    .foregroundColor(isDFS ? .orange : .secondary)
                                if isDFS {
                                    Text("⚠️")
                                        .font(.system(size: 7))
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .frame(height: 120)
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.2)))
    }
    
    private func barColor(count: Int) -> Color {
        let ratio = Double(count) / Double(max(maxCount, 1))
        switch ratio {
        case 0: return .secondary.opacity(0.3)
        case ..<0.25: return .green
        case ..<0.5: return .blue
        case ..<0.75: return .orange
        default: return .red
        }
    }
}

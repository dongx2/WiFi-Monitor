import SwiftUI

struct RSSITrendChartView: View {
    let history: [RSSIDataPoint]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .foregroundColor(.purple)
                Text("自身信号强度趋势")
                    .font(.headline)
                Spacer()
                Text("最近 \(history.count) 次扫描")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.15))
                    .cornerRadius(4)
            }
            
            if history.count < 2 {
                HStack {
                    ProgressView().scaleEffect(0.6)
                    Text("积累数据中...").font(.caption).foregroundColor(.secondary)
                }
                .frame(height: 160)
            } else {
                VStack(spacing: 6) {
                    // 5GHz line on top (usually more important)
                    bandLine(
                        label: "5GHz",
                        color: .blue,
                        values: history.map { $0.rssi5 }
                    )
                    bandLine(
                        label: "2.4GHz",
                        color: .orange,
                        values: history.map { $0.rssi24 }
                    )
                    
                    // Legend
                    HStack(spacing: 20) {
                        legendDot(color: .blue, label: "5GHz")
                        legendDot(color: .orange, label: "2.4GHz")
                        legendDot(color: .green.opacity(0.5), label: "优秀 > -50")
                        legendDot(color: .yellow.opacity(0.5), label: "良好 -50 ~ -65")
                        legendDot(color: .red.opacity(0.3), label: "弱 < -65")
                    }
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.2)))
    }
    
    private func bandLine(label: String, color: Color, values: [Int?]) -> some View {
        let points = values.compactMap { $0 }
        let minRSSI: Int = points.min() ?? -90
        let maxRSSI: Int = points.max() ?? -30
        let range = max(maxRSSI - minRSSI, 1)
        
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(label).font(.caption).fontWeight(.medium)
                Spacer()
                if let latest = points.last {
                    Text("\(latest) dBm")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(rssiColor(latest))
                }
                // Variance indicator
                if points.count >= 3 {
                    let variance = calculateVariance(points.map(Double.init))
                    Text(varianceIndicator(variance))
                        .font(.caption2)
                }
            }
            
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    // Signal quality bands
                    VStack(spacing: 0) {
                        Rectangle().fill(Color.green.opacity(0.05))
                            .frame(height: qualityBandHeight(geo: geo, minRSSI: minRSSI, range: range, threshold: -50))
                        Rectangle().fill(Color.yellow.opacity(0.05))
                            .frame(height: qualityBandHeight(geo: geo, minRSSI: minRSSI, range: range, threshold: -65) - qualityBandHeight(geo: geo, minRSSI: minRSSI, range: range, threshold: -50))
                        Rectangle().fill(Color.red.opacity(0.05))
                    }
                    
                    // Line chart
                    if points.count >= 2 {
                        Path { path in
                            for (i, rssi) in points.enumerated() {
                                let x = CGFloat(i) / CGFloat(max(points.count - 1, 1)) * geo.size.width
                                let y = CGFloat(maxRSSI - rssi) / CGFloat(range) * geo.size.height
                                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                                else { path.addLine(to: CGPoint(x: x, y: y)) }
                            }
                        }
                        .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        
                        // Dots at data points (show last few)
                        ForEach(Array(points.enumerated().suffix(10)), id: \.offset) { i, rssi in
                            let x = CGFloat(i) / CGFloat(max(points.count - 1, 1)) * geo.size.width
                            let y = CGFloat(maxRSSI - rssi) / CGFloat(range) * geo.size.height
                            Circle()
                                .fill(color)
                                .frame(width: 4, height: 4)
                                .position(x: x, y: y)
                        }
                    }
                }
            }
            .frame(height: 60)
        }
    }
    
    private func qualityBandHeight(geo: GeometryProxy, minRSSI: Int, range: Int, threshold: Int) -> CGFloat {
        let normalized = CGFloat(max(-threshold + minRSSI, 0)) / CGFloat(range) * geo.size.height
        return min(normalized, geo.size.height)
    }
    
    private func rssiColor(_ rssi: Int) -> Color {
        switch rssi {
        case ..<(-80): return .red
        case ..<(-65): return .yellow
        case ..<(-50): return .blue
        default: return .green
        }
    }
    
    private func calculateVariance(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let mean = values.reduce(0, +) / Double(values.count)
        return values.map { pow($0 - mean, 2) }.reduce(0, +) / Double(values.count)
    }
    
    private func varianceIndicator(_ variance: Double) -> String {
        if variance < 2 { return "稳定"
        } else if variance < 8 { return "小幅波动" }
        else if variance < 20 { return "波动较大" }
        else { return "剧烈波动" }
    }
    
    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label)
        }
    }
}


import SwiftUI

struct AdviceCardView: View {
    let advice24: BandAdvice?
    let advice5: BandAdvice?
    let trend24: TrendAnalysis?
    let trend5: TrendAnalysis?
    let scanCount: Int
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(.yellow)
                Text("优化建议")
                    .font(.headline)
                Spacer()
                Text("基于 \(scanCount) 次历史扫描 · 自动判定干预必要性")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            // Legend
            HStack(spacing: 16) {
                interventionLegend(color: .green, text: "无需干预")
                interventionLegend(color: .orange, text: "持续观察")
                interventionLegend(color: .red, text: "建议切换")
            }
            .font(.caption2)
            .foregroundColor(.secondary)
            
            Divider()
            
            // 2.4GHz section
            if let a = advice24 {
                trendSection(advice: a, trend: trend24, icon: "antenna.radiowaves.left.and.right")
            }
            
            if advice5 != nil && trend24 != nil {
                Divider().padding(.vertical, 4)
            }
            
            // 5GHz section
            if let a = advice5 {
                trendSection(advice: a, trend: trend5, icon: "wave.3.right")
            }
            
            if advice24 == nil && advice5 == nil {
                HStack {
                    ProgressView().scaleEffect(0.6)
                    Text("积累扫描数据中...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.2)))
    }
    
    private func interventionLegend(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text)
        }
    }
    
    private func trendSection(advice: BandAdvice, trend: TrendAnalysis?, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // Band header
            HStack(spacing: 6) {
                Image(systemName: icon).font(.caption)
                Text(advice.band).font(.subheadline).fontWeight(.semibold)
                Spacer()
                healthBadge(advice.healthScore)
            }
            
            // Decision badge
            if let trend = trend {
                decisionBanner(trend: trend)
            }
            
            // Channel comparison
            HStack(spacing: 6) {
                // Current
                VStack(spacing: 2) {
                    Text("当前 ch\(advice.currentChannel)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text("\(advice.currentChannelCongestion)")
                        .font(.system(.callout, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(advice.severity == .good ? .green : .red)
                    Text("干扰")
                        .font(.system(size: 9))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                
                Image(systemName: advice.currentChannel != advice.bestChannel ? "arrow.right" : "equal")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                // Best
                VStack(spacing: 2) {
                    Text("最佳 ch\(advice.bestChannel)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text("\(advice.bestChannelCongestion)")
                        .font(.system(.callout, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(.green)
                    Text("干扰")
                        .font(.system(size: 9))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 4)
            
            // DFS warning
            if advice.isCurrentDFS {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                        .font(.caption2)
                    Text("当前使用 DFS 信道，路由器检测到雷达信号会强制跳频（信号中断 ~1秒），可能造成波动")
                        .font(.system(size: 9))
                        .foregroundColor(.orange)
                }
                .padding(6)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(6)
            }
            
            // Bandwidth risk
            if let risk = advice.bandwidthRisk {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .foregroundColor(.red)
                        .font(.caption2)
                    Text("带宽重叠风险: \(risk.detail)")
                        .font(.system(size: 9))
                        .foregroundColor(.red)
                }
                .padding(6)
                .background(Color.red.opacity(0.08))
                .cornerRadius(6)
            }
            
            // Trend & stability indicators
            if let trend = trend {
                HStack(spacing: 12) {
                    trendIndicator(
                        icon: trend.trend.icon,
                        label: "趋势",
                        value: trend.trend.rawValue,
                        color: trendColor(trend.trend)
                    )
                    trendIndicator(
                        icon: "scope",
                        label: "稳定性",
                        value: trend.stability.rawValue,
                        color: stabilityColor(trend.stability)
                    )
                    
                    Spacer()
                    
                    // Historical avg
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("历史均值")
                            .font(.system(size: 8))
                            .foregroundColor(.secondary)
                        Text(String(format: "%.1f 干扰", trend.currentAvgCongestion))
                            .font(.caption2)
                            .fontWeight(.medium)
                    }
                }
            }
        }
    }
    
    private func decisionBanner(trend: TrendAnalysis) -> some View {
        HStack(spacing: 8) {
            Image(systemName: trend.shouldIntervene ? "exclamationmark.shield.fill" : "checkmark.shield.fill")
                .font(.title3)
                .foregroundColor(trend.shouldIntervene ? .red : .green)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(trend.shouldIntervene ? "建议切换信道" : "无需干预")
                    .font(.callout)
                    .fontWeight(.semibold)
                    .foregroundColor(trend.shouldIntervene ? .red : .green)
                Text(trend.interventionReason)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(10)
        .background(trend.shouldIntervene ? Color.red.opacity(0.08) : Color.green.opacity(0.06))
        .cornerRadius(8)
    }
    
    private func trendIndicator(icon: String, label: String, value: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundColor(color)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.system(size: 8)).foregroundColor(.secondary)
                Text(value).font(.caption2).fontWeight(.medium)
            }
        }
    }
    
    private func healthBadge(_ score: Int) -> some View {
        let color: Color = {
            switch score {
            case 80...: return .green
            case 50...: return .orange
            default: return .red
            }
        }()
        return Text("\(score)分")
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundColor(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(color.opacity(0.12))
            .cornerRadius(4)
    }
    
    private func trendColor(_ trend: CongestionTrend) -> Color {
        switch trend {
        case .improving: return .green
        case .stable: return .blue
        case .worsening: return .red
        case .fluctuating: return .orange
        }
    }
    
    private func stabilityColor(_ stability: ChannelStability) -> Color {
        switch stability {
        case .rockSolid: return .green
        case .stable: return .blue
        case .moderate: return .yellow
        case .unstable: return .orange
        case .volatile: return .red
        }
    }
}

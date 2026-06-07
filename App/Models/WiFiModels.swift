import Foundation
import CoreWLAN

// MARK: - DFS Channel Info
struct DFSInfo {
    // DFS channels (require radar detection, can cause forced channel switches)
    static let dfsChannelRanges: [ClosedRange<Int>] = [52...64, 100...144]
    static let nonDFSChannels5: Set<Int> = [36, 40, 44, 48, 149, 153, 157, 161, 165]
    
    static func isDFS(_ channel: Int) -> Bool {
        dfsChannelRanges.contains { $0.contains(channel) }
    }
    
    static func dfsRiskLabel(_ channel: Int) -> String? {
        isDFS(channel) ? "⚠️ DFS" : nil
    }
    
    static func dfsExplanation(_ channel: Int) -> String {
        if 52...64 ~= channel {
            return "DFS 信道 (UNII-2)：路由器检测到雷达信号会强制跳频，导致 5GHz 信号中断"
        } else if 100...144 ~= channel {
            return "DFS 信道 (UNII-2e/2c)：雷达检测敏感，可能频繁触发信道切换"
        }
        return ""
    }
}

// MARK: - Bandwidth Overlap
struct BandwidthOverlap {
    // Maps control channel + bandwidth (MHz) → affected channels
    static func affectedChannels(control: Int, bandwidth: Int) -> [Int] {
        let step = 4
        let span: Int
        switch bandwidth {
        case 20: span = 1
        case 40: span = 2
        case 80: span = 4
        case 160: span = 8
        default: span = 1
        }
        return (0..<span).map { control + $0 * step }
    }
    
    static func overlappingNeighbors(
        control: Int, bandwidth: Int, networks: [WiFiNetwork]
    ) -> [WiFiNetwork] {
        let affected = Set(affectedChannels(control: control, bandwidth: bandwidth))
        return networks.filter { n in
            affected.contains(n.channel) && n.rssi < -30
        }
    }
    
    static func label(_ width: Int) -> String {
        switch width {
        case 20: return "20MHz"
        case 40: return "40MHz"
        case 80: return "80MHz"
        case 160: return "160MHz ⚠️"
        default: return "\(width)MHz"
        }
    }
    
    static func bandwidthRisk(
        control: Int, assumedBandwidth: Int, networks: [WiFiNetwork]
    ) -> (level: String, detail: String, neighbors: [WiFiNetwork]) {
        let neighbors = overlappingNeighbors(control: control, bandwidth: assumedBandwidth, networks: networks)
        if neighbors.isEmpty {
            return ("安全", "无邻频干扰", [])
        } else if neighbors.count <= 1 {
            return ("轻微", "\(neighbors.count) 个邻频网络", neighbors)
        } else if neighbors.count <= 3 {
            return ("中度", "\(neighbors.count) 个网络落在带宽覆盖范围内", neighbors)
        } else {
            return ("严重", "\(neighbors.count) 个邻频网络，建议降低带宽", neighbors)
        }
    }
}

// MARK: - RSSI History
struct RSSIDataPoint: Identifiable {
    let id = UUID()
    let timestamp: Date
    let rssi24: Int?
    let rssi5: Int?
}


// MARK: - Network Data
struct WiFiNetwork: Identifiable {
    let id = UUID()
    let bssid: String
    let channel: Int
    let band: String
    let rssi: Int
    let channelWidth: Int
    
    var bandColor: String {
        band == "2.4GHz" ? "orange" : "blue"
    }
    
    var signalLevel: SignalLevel {
        switch rssi {
        case ..<(-80): return .poor
        case ..<(-65): return .fair
        case ..<(-50): return .good
        default: return .excellent
        }
    }
}

enum SignalLevel: String {
    case excellent = "优秀"
    case good = "良好"
    case fair = "一般"
    case poor = "较弱"
    
    var color: String { "signal" + rawValue }
}

// MARK: - Scan Result
struct ScanResult {
    let timestamp: Date
    let networks: [WiFiNetwork]
    
    var networks24: [WiFiNetwork] {
        networks.filter { $0.band == "2.4GHz" }
    }
    
    var networks5: [WiFiNetwork] {
        networks.filter { $0.band == "5GHz" }
    }
}

// MARK: - Channel Analysis
struct ChannelScore: Identifiable {
    let id = UUID()
    let channel: Int
    let score: Double
    let directCount: Int
    let overlapCount: Int
    let band: String
}

// MARK: - Overlap Map
struct ChannelOverlap {
    static let map24: [Int: [Int]] = [
        1: [1,2,3,4], 2: [1,2,3,4,5], 3: [1,2,3,4,5,6],
        4: [2,3,4,5,6,7], 5: [3,4,5,6,7,8], 6: [4,5,6,7,8,9],
        7: [5,6,7,8,9,10], 8: [6,7,8,9,10,11], 9: [7,8,9,10,11,12],
        10: [8,9,10,11,12,13], 11: [9,10,11,12,13],
        12: [10,11,12,13], 13: [11,12,13]
    ]
    
    static let nonOverlap24 = [1, 6, 11, 13]
    static let channels24 = Array(1...13)
    static let channels5 = [36,40,44,48,52,56,60,64,100,104,108,112,116,120,124,128,132,136,140,144,149,153,157,161,165]
}

// MARK: - Optimization Advice

struct BandAdvice: Identifiable {
    let id = UUID()
    let band: String
    let currentChannel: Int
    let currentChannelCongestion: Int
    let healthScore: Int          // 0-100
    let bestChannel: Int
    let bestChannelCongestion: Int
    let improvement: String
    let action: String
    let severity: AdviceSeverity
    let isCurrentDFS: Bool        // Is current channel a DFS channel?
    let bestChannelDFS: Bool
    let bandwidthRisk: (level: String, detail: String)?  // Wide bandwidth interference
}

enum AdviceSeverity {
    case good, warning, critical
    
    var color: String { "\(self)" }
    var label: String {
        switch self {
        case .good: return "良好"
        case .warning: return "建议调整"
        case .critical: return "强烈建议"
        }
    }
}

// MARK: - Recommendation Engine

struct RecommendationEngine {
    
    /// Detect the user's own network: strongest signal per band
    static func detectOwnNetwork(in networks: [WiFiNetwork], band: String) -> WiFiNetwork? {
        networks
            .filter { $0.band == band }
            .max(by: { $0.rssi < $1.rssi })
    }
    
    /// Count networks overlapping with a channel
    static func congestion(for channel: Int, in counts: [Int: Int]) -> Int {
        let direct = counts[channel] ?? 0
        let overlap = ChannelOverlap.map24[channel]?.reduce(0) { acc, nch in
            acc + (nch != channel ? (counts[nch] ?? 0) : 0)
        } ?? 0
        return direct + overlap
    }
    
    /// Generate advice for a band
    static func analyze(band: String, networks: [WiFiNetwork], scores: [ChannelScore]) -> BandAdvice? {
        let bandNetworks = networks.filter { $0.band == band }
        guard !bandNetworks.isEmpty, let own = detectOwnNetwork(in: networks, band: band) else {
            return nil
        }
        
        // Count per channel
        var counts: [Int: Int] = [:]
        for n in bandNetworks { counts[n.channel, default: 0] += 1 }
        
        let currentCh = own.channel
        let currentCongestion = congestion(for: currentCh, in: counts)
        
        // Best alternative
        guard let best = scores.first else { return nil }
        let bestCongestion = congestion(for: best.channel, in: counts)
        
        // Health score
        let maxCongestion = max(currentCongestion, bestCongestion, 1)
        let rawScore = max(0, 100 - Int(Double(currentCongestion) / Double(maxCongestion) * 100))
        let healthScore: Int
        if currentCongestion <= 1 { healthScore = 90 + rawScore / 10 }
        else if currentCongestion <= 3 { healthScore = 60 + rawScore / 3 }
        else { healthScore = rawScore }
        
        // Severity
        let severity: AdviceSeverity
        if best.channel == currentCh {
            severity = .good
        } else if currentCongestion <= 2 {
            severity = .good
        } else if currentCongestion <= 4 {
            severity = .warning
        } else {
            severity = .critical
        }
        
        // DFS check
        let currentDFS = band == "5GHz" && DFSInfo.isDFS(currentCh)
        let bestDFS = band == "5GHz" && DFSInfo.isDFS(best.channel)
        
        // Bandwidth risk: assuming 80MHz as default, warn if interference found
        var bwRisk: (level: String, detail: String)? = nil
        if band == "5GHz" {
            let risk = BandwidthOverlap.bandwidthRisk(control: currentCh, assumedBandwidth: 80, networks: networks)
            if risk.level != "安全" {
                bwRisk = (risk.level, risk.detail)
            }
        }
        
        // Improvement text
        let improvement: String
        if best.channel == currentCh {
            improvement = "已在使用最优信道，无需调整"
        } else {
            let reduction = currentCongestion - bestCongestion
            improvement = "干扰网络减少 \(reduction) 个"
        }
        
        // Action
        let action: String
        if best.channel == currentCh {
            action = "当前信道 \(currentCh) 为最优选择"
        } else {
            action = "将 \(band) 从信道 \(currentCh) 切换到信道 \(best.channel)"
        }
        
        return BandAdvice(
            band: band,
            currentChannel: currentCh,
            currentChannelCongestion: currentCongestion,
            healthScore: min(100, max(0, healthScore)),
            bestChannel: best.channel,
            bestChannelCongestion: bestCongestion,
            improvement: improvement,
            action: action,
            severity: severity,
            isCurrentDFS: currentDFS,
            bestChannelDFS: bestDFS,
            bandwidthRisk: bwRisk
        )
    }
}

// MARK: - Scan History & Trend Analysis

struct ChannelSnapshot: Identifiable {
    let id = UUID()
    let timestamp: Date
    let channelCounts24: [Int: Int]
    let channelCounts5: [Int: Int]
    let currentChannel24: Int
    let currentChannel5: Int
}

struct TrendAnalysis {
    let band: String
    let currentChannel: Int
    let currentAvgCongestion: Double
    let bestChannel: Int
    let bestAvgCongestion: Double
    let improvement: Int
    let trend: CongestionTrend
    let stability: ChannelStability
    let shouldIntervene: Bool
    let interventionReason: String
}

enum CongestionTrend: String {
    case improving = "改善中"
    case stable = "稳定"
    case worsening = "恶化中"
    case fluctuating = "波动"
    
    var icon: String {
        switch self {
        case .improving: return "arrow.down.right"
        case .stable: return "equal"
        case .worsening: return "arrow.up.right"
        case .fluctuating: return "waveform.path"
        }
    }
    
    var color: String {
        switch self {
        case .improving: return "green"
        case .stable: return "blue"
        case .worsening: return "red"
        case .fluctuating: return "orange"
        }
    }
}

enum ChannelStability: String {
    case rockSolid = "极稳定"
    case stable = "稳定"
    case moderate = "一般"
    case unstable = "不稳定"
    case volatile = "剧烈波动"
}

// MARK: - Intervention Policy

struct InterventionPolicy {
    let band: String
    let minSignificantImprovement: Int
    let persistenceRequired: Int       // consecutive scans
    let cooldownMinutes: Int
    let criticalThreshold: Int         // always recommend above this
}

struct InterventionEngine {
    
    static let policy24 = InterventionPolicy(
        band: "2.4GHz",
        minSignificantImprovement: 3,
        persistenceRequired: 3,
        cooldownMinutes: 30,
        criticalThreshold: 8
    )
    
    static let policy5 = InterventionPolicy(
        band: "5GHz",
        minSignificantImprovement: 1,
        persistenceRequired: 2,
        cooldownMinutes: 15,
        criticalThreshold: 4
    )
    
    /// Analyze history and decide whether to recommend intervention
    static func analyze(
        band: String,
        currentChannel: Int,
        bestChannel: Int,
        recentSnapshots: [ChannelSnapshot],
        lastRecommendationTime: Date?
    ) -> TrendAnalysis {
        
        let policy = band == "2.4GHz" ? policy24 : policy5
        
        // Calculate average congestion from history
        let currentCongestions = recentSnapshots.map { snap in
            band == "2.4GHz"
                ? congestion(for: currentChannel, in: snap.channelCounts24)
                : congestion(for: currentChannel, in: snap.channelCounts5)
        }
        let bestCongestions = recentSnapshots.map { snap in
            band == "2.4GHz"
                ? congestion(for: bestChannel, in: snap.channelCounts24)
                : congestion(for: bestChannel, in: snap.channelCounts5)
        }
        
        let currentAvg = currentCongestions.isEmpty ? 0 : Double(currentCongestions.reduce(0, +)) / Double(currentCongestions.count)
        let bestAvg = bestCongestions.isEmpty ? 0 : Double(bestCongestions.reduce(0, +)) / Double(bestCongestions.count)
        let rawImprovement = Int(currentAvg - bestAvg)
        let improvement = max(0, rawImprovement)
        
        // Trend: compare first half vs second half
        let half = currentCongestions.count / 2
        let trend: CongestionTrend
        if currentCongestions.count >= 4 {
            let firstHalf = Array(currentCongestions[0..<half])
            let secondHalf = Array(currentCongestions[half...])
            let firstAvg = Double(firstHalf.reduce(0, +)) / Double(firstHalf.count)
            let secondAvg = Double(secondHalf.reduce(0, +)) / Double(secondHalf.count)
            let delta = secondAvg - firstAvg
            if delta > 1.0 {
                trend = .worsening
            } else if delta < -1.0 {
                trend = .improving
            } else if abs(delta) <= 0.5 {
                trend = .stable
            } else {
                trend = .fluctuating
            }
        } else {
            trend = .stable
        }
        
        // Stability: variance of current channel congestion
        let stability: ChannelStability
        if currentCongestions.count >= 3 {
            let variance = calculateVariance(currentCongestions.map(Double.init))
            if variance < 0.3 { stability = .rockSolid }
            else if variance < 1.0 { stability = .stable }
            else if variance < 2.5 { stability = .moderate }
            else if variance < 5.0 { stability = .unstable }
            else { stability = .volatile }
        } else {
            stability = .moderate
        }
        
        // Decision: should we intervene?
        var shouldIntervene = false
        var interventionReason = ""
        
        if currentChannel == bestChannel {
            interventionReason = "已在使用最优信道"
        } else if Int(currentAvg) >= policy.criticalThreshold {
            shouldIntervene = true
            interventionReason = "当前信道拥堵严重（\(Int(currentAvg)) 个干扰，临界值 \(policy.criticalThreshold)）"
        } else if improvement < policy.minSignificantImprovement {
            interventionReason = "改善不显著（\(improvement) 个，需 ≥ \(policy.minSignificantImprovement) 个），无需切换"
        } else if recentSnapshots.count < policy.persistenceRequired {
            interventionReason = "数据不足，需 \(policy.persistenceRequired) 次扫描确认"
        } else {
            // Check persistence: last N scans must all show improvement
            let recent = Array(currentCongestions.suffix(policy.persistenceRequired))
            let bestRecent = Array(bestCongestions.suffix(policy.persistenceRequired))
            let persistent = zip(recent, bestRecent).allSatisfy { c, b in
                (c - b) >= policy.minSignificantImprovement
            }
            
            if !persistent {
                interventionReason = "拥堵改善不稳定，暂不建议切换"
            } else if let lastRec = lastRecommendationTime,
                      Date().timeIntervalSince(lastRec) < Double(policy.cooldownMinutes * 60) {
                let remaining = Int(Double(policy.cooldownMinutes) - Date().timeIntervalSince(lastRec) / 60)
                interventionReason = "距上次建议不足 \(policy.cooldownMinutes) 分钟（剩余 \(remaining) 分钟）"
            } else {
                shouldIntervene = true
                interventionReason = "持续拥堵：当前 \(Int(currentAvg)) 个 → 最佳 \(Int(bestAvg)) 个，改善 \(improvement) 个"
            }
        }
        
        return TrendAnalysis(
            band: band,
            currentChannel: currentChannel,
            currentAvgCongestion: currentAvg,
            bestChannel: bestChannel,
            bestAvgCongestion: bestAvg,
            improvement: improvement,
            trend: trend,
            stability: stability,
            shouldIntervene: shouldIntervene,
            interventionReason: interventionReason
        )
    }
    
    static func congestion(for channel: Int, in counts: [Int: Int]) -> Int {
        let direct = counts[channel] ?? 0
        let overlap = ChannelOverlap.map24[channel]?.reduce(0) { acc, nch in
            acc + (nch != channel ? (counts[nch] ?? 0) : 0)
        } ?? 0
        return direct + overlap
    }
    
    static func calculateVariance(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let mean = values.reduce(0, +) / Double(values.count)
        let squaredDiffs = values.map { pow($0 - mean, 2) }
        return squaredDiffs.reduce(0, +) / Double(values.count)
    }
}

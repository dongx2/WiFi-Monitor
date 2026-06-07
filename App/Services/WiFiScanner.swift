import Foundation
import CoreWLAN
import Combine

class WiFiScanner: ObservableObject {
    @Published var scanResult: ScanResult?
    @Published var isScanning = false
    @Published var errorMessage: String?
    @Published var channelScores24: [ChannelScore] = []
    @Published var channelScores5: [ChannelScore] = []
    @Published var advice24: BandAdvice?
    @Published var advice5: BandAdvice?
    
    // History & trend
    @Published var trend24: TrendAnalysis?
    @Published var trend5: TrendAnalysis?
    @Published var scanHistory: [ChannelSnapshot] = []
    @Published var rssiHistory: [RSSIDataPoint] = []
    private var lastRecommendationTime24: Date?
    private var lastRecommendationTime5: Date?
    private let maxHistory = 20
    private let maxRSSIHistory = 60

    
    private var timer: Timer?
    private let client = CWWiFiClient.shared()
    
    var interface: CWInterface? {
        client.interface()
    }
    
    var isWiFiOn: Bool {
        interface?.powerOn() ?? false
    }
    
    func startAutoScan(interval: TimeInterval = 10) {
        scan()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.scan()
        }
    }
    
    func stopAutoScan() {
        timer?.invalidate()
        timer = nil
    }
    
    func scan() {
        guard let iface = interface else {
            errorMessage = "未找到 WiFi 接口"
            return
        }
        
        guard iface.powerOn() else {
            errorMessage = "WiFi 已关闭"
            return
        }
        
        isScanning = true
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let cwNetworks = try iface.scanForNetworks(withName: nil)
                
                var networks: [WiFiNetwork] = []
                
                for net in cwNetworks {
                    let channel = net.wlanChannel?.channelNumber ?? 0
                    guard channel > 0 else { continue }
                    
                    let bandRaw = net.wlanChannel?.channelBand.rawValue ?? 0
                    let band: String
                    switch bandRaw {
                    case 1: band = "2.4GHz"
                    case 2: band = "5GHz"
                    case 3: band = "6GHz"
                    default: band = "unknown"
                    }
                    
                    networks.append(WiFiNetwork(
                        bssid: net.bssid ?? "——",
                        channel: channel,
                        band: band,
                        rssi: net.rssiValue,
                        channelWidth: net.wlanChannel?.channelWidth.rawValue ?? 0
                    ))
                }
                
                networks.sort { a, b in
                    if a.band != b.band { return a.band < b.band }
                    return a.channel < b.channel
                }
                
                let result = ScanResult(timestamp: Date(), networks: networks)
                
                DispatchQueue.main.async { [weak self] in
                    self?.scanResult = result
                    self?.recordHistory(result)
                    self?.isScanning = false
                    self?.errorMessage = nil
                    self?.analyze(result)
                    self?.runTrendAnalysis(result)
                }
                
            } catch {
                DispatchQueue.main.async { [weak self] in
                    self?.errorMessage = error.localizedDescription
                    self?.isScanning = false
                }
            }
        }
    }
    
    func recordHistory(_ result: ScanResult) {
        let snapshot = ChannelSnapshot(
            timestamp: result.timestamp,
            channelCounts24: Dictionary(grouping: result.networks24, by: { $0.channel })
                .mapValues { $0.count },
            channelCounts5: Dictionary(grouping: result.networks5, by: { $0.channel })
                .mapValues { $0.count },
            currentChannel24: result.networks24.max(by: { $0.rssi < $1.rssi })?.channel ?? 0,
            currentChannel5: result.networks5.max(by: { $0.rssi < $1.rssi })?.channel ?? 0
        )
        scanHistory.append(snapshot)
        if scanHistory.count > maxHistory {
            scanHistory.removeFirst(scanHistory.count - maxHistory)
        }
        
        // Record RSSI for own network (strongest per band)
        let rssiPt = RSSIDataPoint(
            timestamp: result.timestamp,
            rssi24: result.networks24.max(by: { $0.rssi < $1.rssi })?.rssi,
            rssi5: result.networks5.max(by: { $0.rssi < $1.rssi })?.rssi
        )
        rssiHistory.append(rssiPt)
        if rssiHistory.count > maxRSSIHistory {
            rssiHistory.removeFirst(rssiHistory.count - maxRSSIHistory)
        }
    }
    
    func runTrendAnalysis(_ result: ScanResult) {
        guard let own24 = result.networks24.max(by: { $0.rssi < $1.rssi }),
              let own5 = result.networks5.max(by: { $0.rssi < $1.rssi }),
              let best24 = channelScores24.first,
              let best5 = channelScores5.first else { return }
        
        trend24 = InterventionEngine.analyze(
            band: "2.4GHz",
            currentChannel: own24.channel,
            bestChannel: best24.channel,
            recentSnapshots: scanHistory,
            lastRecommendationTime: lastRecommendationTime24
        )
        
        trend5 = InterventionEngine.analyze(
            band: "5GHz",
            currentChannel: own5.channel,
            bestChannel: best5.channel,
            recentSnapshots: scanHistory,
            lastRecommendationTime: lastRecommendationTime5
        )
        
        // Update recommendation timestamps
        if trend24?.shouldIntervene == true { lastRecommendationTime24 = Date() }
        if trend5?.shouldIntervene == true { lastRecommendationTime5 = Date() }
    }
    
    func analyze(_ result: ScanResult) {
        // Count channels
        var counts24: [Int: Int] = [:]
        var counts5: [Int: Int] = [:]
        
        for n in result.networks {
            if n.band == "2.4GHz" {
                counts24[n.channel, default: 0] += 1
            } else if n.band == "5GHz" {
                counts5[n.channel, default: 0] += 1
            }
        }
        
        // Score 2.4GHz non-overlap channels
        var scores24: [ChannelScore] = []
        for ch in ChannelOverlap.nonOverlap24 {
            let direct = counts24[ch] ?? 0
            var overlap = 0.0
            if let neighbors = ChannelOverlap.map24[ch] {
                for nch in neighbors where nch != ch {
                    overlap += Double(counts24[nch] ?? 0) * 0.5
                }
            }
            let total = Double(direct) + overlap
            let overlapCount = ChannelOverlap.map24[ch]?.reduce(0) { acc, nch in
                acc + (nch != ch ? (counts24[nch] ?? 0) : 0)
            } ?? 0
            
            scores24.append(ChannelScore(
                channel: ch,
                score: total,
                directCount: direct,
                overlapCount: overlapCount,
                band: "2.4GHz"
            ))
        }
        scores24.sort { $0.score < $1.score }
        channelScores24 = scores24
        
        // Score 5GHz channels — prefer non-DFS, low-congestion
        var scores5: [ChannelScore] = []
        for ch in ChannelOverlap.channels5 {
            let count = counts5[ch] ?? 0
            let dfsPenalty: Double = DFSInfo.isDFS(ch) ? 2.0 : 0.0
            let score = Double(count) + dfsPenalty
            scores5.append(ChannelScore(channel: ch, score: score, directCount: count, overlapCount: 0, band: "5GHz"))
        }
        // Sort: non-DFS channels first, then by congestion; DFS channels ranked lower
        scores5.sort { a, b in
            let aDFS = DFSInfo.isDFS(a.channel) ? 1 : 0
            let bDFS = DFSInfo.isDFS(b.channel) ? 1 : 0
            if aDFS != bDFS { return aDFS < bDFS }
            return a.score < b.score
        }
        channelScores5 = Array(scores5.prefix(8))
        
        // Generate advice
        if let result = scanResult {
            advice24 = RecommendationEngine.analyze(
                band: "2.4GHz", networks: result.networks, scores: channelScores24
            )
            advice5 = RecommendationEngine.analyze(
                band: "5GHz", networks: result.networks, scores: channelScores5
            )
        }

    }
}

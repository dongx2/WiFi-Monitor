import SwiftUI

struct ContentView: View {
    @StateObject private var scanner = WiFiScanner()
    @State private var refreshInterval: TimeInterval = 10
    
    var body: some View {
        VStack(spacing: 0) {
            headerView
            Divider()
            
            ScrollView {
                VStack(spacing: 14) {
                    if let error = scanner.errorMessage {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.yellow)
                            Text(error).font(.caption)
                            Spacer()
                        }
                        .padding(10)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(8)
                    }
                    
                    if scanner.scanResult != nil {
                        AdviceCardView(
                            advice24: scanner.advice24,
                            advice5: scanner.advice5,
                            trend24: scanner.trend24,
                            trend5: scanner.trend5,
                            scanCount: scanner.scanHistory.count
                        )
                    }
                    
                    if !scanner.rssiHistory.isEmpty {
                        RSSITrendChartView(history: scanner.rssiHistory)
                    }
                    
                    ChartsSection(scanner: scanner)
                    
                    HStack(alignment: .top, spacing: 14) {
                        RecommendationView(
                            title: "2.4GHz 最优信道", scores: scanner.channelScores24, icon: "star.fill")
                        RecommendationView(
                            title: "5GHz 空闲信道", scores: scanner.channelScores5, icon: "sparkles")
                    }
                    
                    if let result = scanner.scanResult {
                        NetworkListView(networks: result.networks)
                    }
                }
                .padding(14)
            }
            
            footerView
        }
        .frame(minWidth: 800, minHeight: 600)
        .onAppear { scanner.startAutoScan(interval: refreshInterval) }
        .onDisappear { scanner.stopAutoScan() }
    }
    
    private var headerView: some View {
        HStack {
            HStack(spacing: 8) {
                Circle()
                    .fill(scanner.isScanning ? Color.green : Color.orange)
                    .frame(width: 8, height: 8)
                Text("WiFi Monitor").font(.title2).fontWeight(.bold)
            }
            Spacer()
            HStack(spacing: 16) {
                if let result = scanner.scanResult {
                    Text("\(result.networks.count) 个网络").font(.caption).foregroundColor(.secondary)
                    Text(result.timestamp, style: .time).font(.caption).foregroundColor(.secondary)
                    Picker("刷新", selection: $refreshInterval) {
                        Text("5秒").tag(5.0)
                        Text("10秒").tag(10.0)
                        Text("30秒").tag(30.0)
                    }
                    .pickerStyle(.segmented).frame(width: 150)
                    .onChange(of: refreshInterval) { _, newVal in
                        scanner.stopAutoScan()
                        scanner.startAutoScan(interval: newVal)
                    }
                }
                Button(action: { scanner.scan() }) {
                    Image(systemName: "arrow.clockwise")
                        .rotationEffect(.degrees(scanner.isScanning ? 360 : 0))
                        .animation(scanner.isScanning ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: scanner.isScanning)
                }
                .disabled(scanner.isScanning)
                .keyboardShortcut("r", modifiers: .command)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }
    
    private var footerView: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: scanner.isWiFiOn ? "wifi" : "wifi.slash").font(.caption)
                Text(scanner.isWiFiOn ? "WiFi 已开启 · 自动刷新 (\(scanner.scanHistory.count) 次历史)" : "WiFi 已关闭")
                    .font(.caption)
            }
            .foregroundColor(.secondary)
            Spacer()
            if let result = scanner.scanResult {
                Text("上次扫描: \(result.timestamp, style: .time)").font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(Color.primary.opacity(0.03))
    }
}

// Extracted to avoid nested if-let issues
struct ChartsSection: View {
    @ObservedObject var scanner: WiFiScanner
    
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            if let result = scanner.scanResult {
                ChannelChartView(band: "2.4GHz", networks: result.networks24, channels: ChannelOverlap.channels24)
                ChannelChartView(band: "5GHz", networks: result.networks5, channels: ChannelOverlap.channels5)
            } else {
                loadingPlaceholder
                loadingPlaceholder
            }
        }
    }
    
    private var loadingPlaceholder: some View {
        VStack(spacing: 8) {
            ProgressView().scaleEffect(0.7)
            Text("扫描中...").font(.caption).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 160)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.2)))
    }
}

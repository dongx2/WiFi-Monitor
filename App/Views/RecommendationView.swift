import SwiftUI

struct RecommendationView: View {
    let title: String
    let scores: [ChannelScore]
    let icon: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon)
                .font(.headline)
            
            if scores.isEmpty {
                Text("暂无数据")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 8)
            } else {
                ForEach(Array(scores.enumerated()), id: \.element.id) { index, score in
                    HStack(spacing: 10) {
                        // Medal
                        Text(medal(for: index))
                            .font(.title3)
                            .frame(width: 24)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Text("信道 \(score.channel)")
                                    .font(.system(.body, design: .rounded))
                                    .fontWeight(.semibold)
                                if score.band == "5GHz" && DFSInfo.isDFS(score.channel) {
                                    Text("DFS ⚠️")
                                        .font(.system(size: 9))
                                        .fontWeight(.bold)
                                        .foregroundColor(.orange)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(Color.orange.opacity(0.15))
                                        .cornerRadius(3)
                                }
                            }
                            Text("直接 \(score.directCount) 个 · 含干扰 \(score.overlapCount) 个")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Text(String(format: "%.1f", score.score))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.secondary.opacity(0.1))
                            .cornerRadius(6)
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 8)
                    .background(index == 0 ? Color.green.opacity(0.08) : Color.clear)
                    .cornerRadius(8)
                    
                    if index < scores.count - 1 {
                        Divider()
                    }
                }
            }
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.2)))
    }
    
    private func medal(for index: Int) -> String {
        switch index {
        case 0: return "🥇"
        case 1: return "🥈"
        case 2: return "🥉"
        default: return "·"
        }
    }
}

# 📡 WiFi Monitor

> 原生 macOS Wi-Fi 分析工具 — 实时扫描、智能诊断、一键优化

![Platform](https://img.shields.io/badge/platform-macOS%2015%2B-blue)
![Swift](https://img.shields.io/badge/swift-5.9-orange)
![License](https://img.shields.io/badge/license-MIT-green)

WiFi Monitor 是一款**原生 SwiftUI macOS 应用**，利用 CoreWLAN 框架实时扫描周围 Wi-Fi 网络，可视化信道拥堵、DFS 风险、带宽重叠，并给出智能信道切换建议。帮助你找到最优信道，告别信号不稳。

---

## ✨ 核心功能

### 📊 信道拥堵图表
- 2.4GHz / 5GHz 双频段**柱状图**，一眼看清每个信道上的网络数量
- DFS 信道橙色高亮 + ⚠️ 标记，避免雷达干扰信道

### 🧠 智能干预引擎
- **持续性校验** — 仅拥堵持续 ≥3 次扫描才触发建议
- **显著性阈值** — 噪音级别的波动自动忽略
- **冷却期保护** — 避免短时间内重复建议
- 综合评分：健康分 (0-100)、趋势、稳定性评级

### ⚡ DFS 信道风险警告
- 自动识别 52-64、100-144 信道范围的 DFS 风险
- 推荐信道时对 DFS 信道施加**惩罚分**，优先推荐非 DFS 信道
- 当前连接信道若为 DFS，明确标注并警告

### 📐 带宽重叠分析
- 检测 160/80/40/20MHz 带宽占用对相邻信道的影响
- 计算宽频网络与你的信道是否存在重叠干扰
- 风险评估：正常 / 注意 / 高风险

### 📈 RSSI 信号趋势
- 自动记录本机信号强度历史（最多 60 个采样点）
- 2.4GHz + 5GHz 双线折线图，质量分区着色（绿/黄/红）
- 方差指示器，直观判断信号稳定性

### 📋 网络列表
- 所有可见 Wi-Fi 网络详情：SSID、BSSID、信道、RSSI、频宽

---

## 🚀 快速开始

### 系统要求
- macOS 15.0+
- Apple Silicon (arm64)

### 编译 & 运行

```bash
git clone https://github.com/your-username/WiFi-Monitor.git
cd WiFi-Monitor
bash build.sh
open "build/WiFi Monitor.app"
```

### 打包 DMG

```bash
bash build.sh   # 自动编译 + 输出 DMG 到 build/
```

---

## 🏗️ 架构

```
WiFi-Monitor-Native/
├── App/
│   ├── WiFiMonitorApp.swift          # 应用入口
│   ├── ContentView.swift             # 主布局
│   ├── Models/
│   │   └── WiFiModels.swift          # 数据模型 & 干预引擎 & DFS/带宽分析
│   ├── Services/
│   │   └── WiFiScanner.swift         # CoreWLAN 扫描 & RSSI 历史追踪
│   └── Views/
│       ├── AdviceCardView.swift      # 干预建议卡片
│       ├── ChannelChartView.swift    # 信道拥堵柱状图
│       ├── RecommendationView.swift  # 最佳信道推荐
│       ├── NetworkListView.swift     # 网络列表
│       └── RSSITrendChartView.swift  # 信号趋势折线图
├── build.sh                          # 编译 + 图标生成 + DMG 打包
└── README.md
```

### 技术栈

| 组件 | 技术 |
|------|------|
| UI | SwiftUI + AppKit |
| Wi-Fi 扫描 | CoreWLAN (`CWInterface`) |
| 编译 | `swiftc` (纯命令行，无 Xcode 项目) |
| 图标 | Python Pillow 生成 ICNS |
| 打包 | `hdiutil` 输出 DMG |

---

## 🆚 与竞品对比

| 功能 | WiFi Explorer | NetSpot | **WiFi Monitor** |
|------|:--:|:--:|:--:|
| 信道扫描 | ✅ | ✅ | ✅ |
| 信道拥堵图表 | ✅ | ✅ | ✅ |
| 智能干预建议 | ❌ | ❌ | ✅ |
| DFS 风险可视化 | ❌ | ❌ | ✅ |
| 带宽重叠分析 | ❌ | ❌ | ✅ |
| RSSI 趋势 + 方差 | ❌ | 部分 | ✅ |
| 原生 macOS | ✅ | ✅ | ✅ |
| 开源免费 | ❌ ($19.99) | ❌ (订阅) | ✅ MIT |

---

## 📄 协议

MIT License

---

## 🙋 常见问题

**Q: 为什么只支持 macOS 15+？**  
A: CoreWLAN 某些 API 需要较新的系统版本。

**Q: 有 iOS 版本吗？**  
A: iOS 不支持 CoreWLAN，Apple 封死了 Wi-Fi 扫描能力。Android 版本在计划中。

**Q: 扫描不到网络？**  
A: 确保在「系统设置 → 隐私与安全性 → 网络」中启用了应用的网络访问权限。

---

*Made with ❤️ for better Wi-Fi*

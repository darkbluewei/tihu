import SwiftUI
import AppKit
import Combine

enum WorldID: Int, CaseIterable, Identifiable {
    case jiangnan, chinatown, rainSnow, cyberpunk, seaside
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .jiangnan: return "江南小镇"
        case .chinatown: return "唐人街"
        case .rainSnow: return "雨夜雪景"
        case .cyberpunk: return "赛博朋克都市"
        case .seaside: return "海滨"
        }
    }
    var next: WorldID { WorldID(rawValue: (rawValue + 1) % WorldID.allCases.count) ?? .jiangnan }
}

enum Season: Int, CaseIterable, Identifiable {
    case spring, summer, autumn, winter
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .spring: return "春"
        case .summer: return "夏"
        case .autumn: return "秋"
        case .winter: return "冬"
        }
    }
    var symbol: String {
        switch self {
        case .spring: return "leaf"
        case .summer: return "sun.max"
        case .autumn: return "wind"
        case .winter: return "snowflake"
        }
    }
    var next: Season { Season(rawValue: (rawValue + 1) % 4) ?? .spring }
}

enum CameraMode {
    case tour, free
    var title: String { self == .tour ? "自动巡游" : "自由观察" }
}

struct Outfit: Equatable {
    var hat = "bucket"
    var clothes = "none"
    var shoes = "sneaker"
    var bikeColor = "red"
    var customColor: [Double]? = nil
    var bikeStyle = "retro"
    var bell = true
    var basket = false
    var tailLight = true
}

final class AppState: ObservableObject {
    @Published var world: WorldID = .jiangnan
    @Published var season: Season = .spring
    @Published var cameraMode: CameraMode = .tour
    @Published var autoWorld = true
    @Published var autoSeason = true
    @Published var outfit = Outfit()
    @Published var panelOpen = true
    @Published var thumbnails: [String: NSImage] = [:]
    @Published var loading = true
}

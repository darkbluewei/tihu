import SwiftUI
import AppKit

struct CustomizationPanel: View {
    @EnvironmentObject var state: AppState
    @State private var tab: Tab = .hat

    enum Tab: String, CaseIterable, Identifiable {
        case hat = "帽子", clothes = "衣服", shoes = "鞋子", color = "车身颜色", style = "车身样式", acc = "配件"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("换装").font(.title2.bold())
                Spacer()
                Button { state.panelOpen = false } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 6)], spacing: 6) {
                ForEach(Tab.allCases) { t in
                    Button { tab = t } label: {
                        Text(t.rawValue)
                            .font(.callout)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(tab == t ? Color.accentColor : Color.gray.opacity(0.2), in: RoundedRectangle(cornerRadius: 8))
                            .foregroundColor(tab == t ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            ScrollView {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
    }

    @ViewBuilder private var content: some View {
        let cat = Catalog.shared
        switch tab {
        case .hat:
            grid(parts: cat.data.hats, key: "hat", selected: state.outfit.hat, allowNone: true) { state.outfit.hat = $0 }
        case .clothes:
            grid(parts: cat.data.clothes, key: "clothes", selected: state.outfit.clothes, allowNone: true) { state.outfit.clothes = $0 }
        case .shoes:
            grid(parts: cat.data.shoes, key: "shoes", selected: state.outfit.shoes, allowNone: true) { state.outfit.shoes = $0 }
        case .style:
            grid(parts: cat.data.bikeStyles, key: "style", selected: state.outfit.bikeStyle, allowNone: false) { state.outfit.bikeStyle = $0 }
        case .color:
            colorGrid
        case .acc:
            VStack(alignment: .leading, spacing: 12) {
                Toggle("车铃", isOn: $state.outfit.bell)
                Toggle("车筐", isOn: $state.outfit.basket)
                Toggle("尾灯", isOn: $state.outfit.tailLight)
            }
            .toggleStyle(.switch)
            .padding(.top, 4)
        }
    }

    private func grid(parts: [Part], key: String, selected: String, allowNone: Bool, pick: @escaping (String) -> Void) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 10)], spacing: 10) {
            if allowNone {
                Tile(title: "无", image: nil, color: nil, symbol: "nosign", selected: selected == "none") { pick("none") }
            }
            ForEach(parts) { p in
                Tile(title: p.name, image: state.thumbnails["\(key).\(p.id)"], color: nil, symbol: "questionmark",
                     selected: selected == p.id) { pick(p.id) }
            }
        }
    }

    private var colorGrid: some View {
        let cat = Catalog.shared
        return VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 60), spacing: 10)], spacing: 10) {
                ForEach(cat.data.bikeColors) { p in
                    Tile(title: p.name, image: nil, color: Color(nsColor: p.uiColor), symbol: "circle",
                         selected: state.outfit.bikeColor == p.id) {
                        state.outfit.bikeColor = p.id
                    }
                }
            }
            ColorPicker("自定义颜色", selection: Binding<Color>(
                get: {
                    if let c = state.outfit.customColor { return Color(nsColor: NSColor(rgbArray: c)) }
                    return Color.red
                },
                set: { newColor in
                    let ns = NSColor(newColor).usingColorSpace(.sRGB) ?? NSColor.red
                    state.outfit.customColor = [Double(ns.redComponent), Double(ns.greenComponent), Double(ns.blueComponent)]
                    state.outfit.bikeColor = "custom"
                }))
        }
    }
}

struct Tile: View {
    let title: String
    let image: NSImage?
    let color: Color?
    let symbol: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(Color.gray.opacity(0.18))
                    if let c = color {
                        Circle().fill(c).frame(width: 34, height: 34)
                            .overlay(Circle().stroke(Color.white.opacity(0.6), lineWidth: 1))
                    } else if let img = image {
                        Image(nsImage: img).resizable().scaledToFit().padding(2)
                    } else {
                        Image(systemName: symbol).font(.title2).foregroundColor(.secondary)
                    }
                }
                .frame(height: color == nil ? 80 : 52)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? Color.accentColor : Color.clear, lineWidth: 3))
                Text(title).font(.caption).foregroundColor(.primary)
            }
        }
        .buttonStyle(.plain)
    }
}

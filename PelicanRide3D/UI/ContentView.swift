import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var director: Director

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                SceneHost()
                    .ignoresSafeArea()
                VStack {
                    HStack(alignment: .top) {
                        HUDView()
                        Spacer()
                    }
                    Spacer()
                    ControlBar()
                }
                .padding(14)
                if state.loading {
                    ZStack {
                        Color.black
                        VStack(spacing: 12) {
                            ProgressView()
                            Text("正在生成鹈鹕与场景…").foregroundColor(.white)
                        }
                    }
                    .transition(.opacity)
                }
            }
            if state.panelOpen {
                CustomizationPanel()
                    .frame(width: 330)
                    .background(.regularMaterial)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: state.panelOpen)
        .animation(.easeInOut(duration: 0.5), value: state.loading)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                ThumbnailProvider.generateAll(into: state)
            }
        }
    }
}

struct HUDView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        let cat = Catalog.shared
        let o = state.outfit
        VStack(alignment: .leading, spacing: 4) {
            Text(state.world.title)
                .font(.system(size: 26, weight: .bold, design: .rounded))
            HStack(spacing: 8) {
                Label("季节 \(state.season.title)", systemImage: state.season.symbol)
                Label(state.cameraMode.title, systemImage: state.cameraMode == .tour ? "video" : "hand.draw")
            }
            .font(.callout)
            Text("帽子 \(cat.displayName(cat.data.hats, o.hat)) · 衣服 \(cat.displayName(cat.data.clothes, o.clothes)) · 鞋子 \(cat.displayName(cat.data.shoes, o.shoes))")
                .font(.caption)
            Text("车身 \(cat.bikeStyle(o.bikeStyle).name) · 配件 \(accessorySummary(o))")
                .font(.caption)
        }
        .foregroundColor(.white)
        .padding(12)
        .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
    }

    private func accessorySummary(_ o: Outfit) -> String {
        var a: [String] = []
        if o.bell { a.append("车铃") }
        if o.basket { a.append("车筐") }
        if o.tailLight { a.append("尾灯") }
        return a.isEmpty ? "无" : a.joined(separator: "/")
    }
}

struct ControlBar: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        HStack(spacing: 14) {
            Picker("场景", selection: Binding(get: { state.world }, set: { state.world = $0 })) {
                ForEach(WorldID.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
            .frame(width: 150)

            Toggle("自动换场景", isOn: $state.autoWorld).toggleStyle(.switch)

            Picker("季节", selection: Binding(get: { state.season }, set: { state.season = $0 })) {
                ForEach(Season.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(width: 170)

            Toggle("自动换季", isOn: $state.autoSeason).toggleStyle(.switch)

            Button {
                state.cameraMode = state.cameraMode == .tour ? .free : .tour
            } label: {
                Label(state.cameraMode.title, systemImage: state.cameraMode == .tour ? "video.fill" : "hand.draw.fill")
            }

            Button {
                state.panelOpen.toggle()
            } label: {
                Label("换装", systemImage: "tshirt")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
    }
}

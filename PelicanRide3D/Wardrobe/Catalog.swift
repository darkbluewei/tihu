import Foundation
import AppKit

/// One wearable / selectable item. Everything about how it is generated lives in data:
/// `shape` selects a mesh generator, `color`/`accent` the PBR colours, `params` the numeric knobs.
/// To add a new hat, clothes, shoe, colour or bike style just append an entry to the JSON below.
struct Part: Codable, Identifiable {
    let id: String
    let name: String
    let shape: String
    let color: [Double]
    let accent: [Double]?
    let params: [String: Double]?

    var uiColor: NSColor { NSColor(rgbArray: color) }
    var accentColor: NSColor { NSColor(rgbArray: accent ?? color) }
    func p(_ key: String, _ fallback: Double) -> Float { Float(params?[key] ?? fallback) }

    static func fallback(_ id: String) -> Part {
        Part(id: id, name: id, shape: id, color: [0.8, 0.2, 0.2], accent: nil, params: nil)
    }
}

struct CatalogData: Codable {
    let hats: [Part]
    let clothes: [Part]
    let shoes: [Part]
    let bikeColors: [Part]
    let bikeStyles: [Part]
}

final class Catalog {
    static let shared = Catalog()
    let data: CatalogData

    private init() {
        if let d = try? JSONDecoder().decode(CatalogData.self, from: Data(Catalog.json.utf8)) {
            data = d
        } else {
            data = CatalogData(hats: [], clothes: [], shoes: [], bikeColors: [], bikeStyles: [])
        }
    }

    func hat(_ id: String) -> Part? { data.hats.first { $0.id == id } }
    func clothes(_ id: String) -> Part? { data.clothes.first { $0.id == id } }
    func shoes(_ id: String) -> Part? { data.shoes.first { $0.id == id } }
    func bikeColor(_ id: String) -> Part? { data.bikeColors.first { $0.id == id } }
    func bikeStyle(_ id: String) -> Part { data.bikeStyles.first { $0.id == id } ?? data.bikeStyles.first ?? Part.fallback("retro") }

    func displayName(_ list: [Part], _ id: String) -> String {
        if id == "none" { return "无" }
        return list.first { $0.id == id }?.name ?? "无"
    }

    static let json = """
    {
      "hats": [
        {"id":"bucket","name":"渔夫帽","shape":"bucket","color":[0.30,0.50,0.38],"accent":[0.95,0.88,0.62],"params":{"crown":0.13,"brim":0.23}},
        {"id":"top","name":"礼帽","shape":"top","color":[0.07,0.07,0.09],"accent":[0.72,0.10,0.16],"params":{"height":0.30,"brim":0.20}},
        {"id":"santa","name":"圣诞帽","shape":"santa","color":[0.82,0.08,0.10],"accent":[1.0,1.0,1.0],"params":{"height":0.30}}
      ],
      "clothes": [
        {"id":"vest","name":"马甲","shape":"vest","color":[0.20,0.30,0.55],"accent":[0.95,0.80,0.25],"params":{}},
        {"id":"scarf","name":"围巾","shape":"scarf","color":[0.85,0.15,0.18],"accent":[0.98,0.95,0.90],"params":{}},
        {"id":"raincoat","name":"雨衣","shape":"raincoat","color":[0.98,0.80,0.12],"accent":[0.20,0.20,0.20],"params":{}}
      ],
      "shoes": [
        {"id":"sneaker","name":"运动鞋","shape":"sneaker","color":[0.96,0.96,0.97],"accent":[0.90,0.15,0.15],"params":{}},
        {"id":"boot","name":"长靴","shape":"boot","color":[0.40,0.24,0.12],"accent":[0.15,0.10,0.07],"params":{}},
        {"id":"flipper","name":"蛙鞋","shape":"flipper","color":[0.15,0.70,0.45],"accent":[0.10,0.45,0.60],"params":{}}
      ],
      "bikeColors": [
        {"id":"red","name":"赤红","shape":"color","color":[0.85,0.10,0.12]},
        {"id":"orange","name":"橙","shape":"color","color":[0.98,0.52,0.08]},
        {"id":"yellow","name":"明黄","shape":"color","color":[0.98,0.84,0.12]},
        {"id":"green","name":"草绿","shape":"color","color":[0.15,0.65,0.30]},
        {"id":"teal","name":"湖蓝","shape":"color","color":[0.10,0.62,0.70]},
        {"id":"blue","name":"宝蓝","shape":"color","color":[0.12,0.28,0.85]},
        {"id":"purple","name":"紫","shape":"color","color":[0.52,0.22,0.80]},
        {"id":"pink","name":"粉","shape":"color","color":[0.96,0.45,0.66]},
        {"id":"black","name":"曜黑","shape":"color","color":[0.06,0.06,0.08]},
        {"id":"white","name":"珍珠白","shape":"color","color":[0.93,0.93,0.92]}
      ],
      "bikeStyles": [
        {"id":"retro","name":"复古款","shape":"retro","color":[0.8,0.2,0.2],"params":{"wheel":0.47,"tire":0.022,"bars":0,"topDrop":0.16,"fork":0,"tan":1,"radius":0.021}},
        {"id":"road","name":"公路款","shape":"road","color":[0.8,0.2,0.2],"params":{"wheel":0.44,"tire":0.013,"bars":1,"topDrop":0.0,"fork":0,"tan":0,"radius":0.019}},
        {"id":"mtb","name":"越野款","shape":"mtb","color":[0.8,0.2,0.2],"params":{"wheel":0.50,"tire":0.045,"bars":2,"topDrop":0.04,"fork":1,"tan":0,"radius":0.028}}
      ]
    }
    """
}

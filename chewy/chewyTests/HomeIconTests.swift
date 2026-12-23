import Foundation
import Testing

@testable import chewy

/// iOS cannot switch to an icon that is not in the app: every look of the Mirror has to have its own.
@MainActor struct HomeIconTests {
    private func dressed(_ look: [String: String], hat: String = "none") -> CampSave {
        var save = CampSave()
        save.mirror = look
        save.exploration = CampExploration(found: CampExploration.routes)
        save.wearHat(hat)
        return save
    }

    @Test func everyLookHasItsIcon() throws {
        let icons = try #require(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        #expect(icons["CFBundlePrimaryIcon"] != nil)
        let declared = try #require(icons["CFBundleAlternateIcons"] as? [String: [String: [String]]])
        func options(_ field: String) -> [String] { MirrorCatalog.shared.options[field]!.map { $0[0] } }
        var plain = 0
        var worn = Set<String>()
        for skin in options("skin") {
            for hair in options("hair") {
                for hat in options("headwear") {
                    for glasses in options("eyewear") {
                        for moustache in ["false", "true"] {
                            let look = ["skin": skin, "hair": hair, "eyewear": glasses, "moustache": moustache]
                            if let name = dressed(look, hat: hat).homeIcon { worn.insert(name) } else { plain += 1 }
                        }
                    }
                }
            }
        }
        // Only Chewy as he comes wears the main icon, and no icon is left without a look.
        #expect(plain == 1)
        #expect(worn == Set(declared.keys))
        for name in worn { #expect(declared[name] == ["CFBundleIconFiles": [name]]) }
        // The Mirror shows the main icon as well.
        for name in worn.union([CampSave().portrait]) {
            for size in ["@2x", "@3x"] {
                #expect(Bundle.main.url(forResource: name + size, withExtension: "png") != nil, "\(name)\(size)")
            }
        }
    }

    @Test func anIconShowsOnlyTheHead() {
        #expect(CampSave().homeIcon == nil)
        let clothes = ["base": "girl", "topStyle": "lava", "shirt": "blue", "shoes": "frog", "freckles": "true"]
        #expect(dressed(clothes).homeIcon == nil)
        let head = ["skin": "deep", "hair": "curls", "eyewear": "round", "moustache": "true"]
        #expect(dressed(head, hat: "hat-bucket").homeIcon == "chewy-deep-curls-bucket-round-moustache")
        #expect(dressed(clothes.merging(head) { $1 }).homeIcon == "chewy-deep-curls-round-moustache")
    }

    @Test func thePersonMayKeepTheMainIcon() {
        var save = dressed(["skin": "bronze"], hat: "hat-cap")
        #expect(save.homeIcon == "chewy-bronze-short-cap")
        save.dressesIcon = false
        #expect(save.homeIcon == nil)
    }
}

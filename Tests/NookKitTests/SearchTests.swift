import CoreGraphics
import Testing
@testable import NookKit

@Suite struct Search {
    @Test func livePreviewsFitWithoutUpscaling() {
        #expect(WindowSearch.previewSize(.zero, pixelScale: 2) == nil)
        #expect(WindowSearch.previewSize(CGSize(width: 1920, height: 1080), pixelScale: 2) == CGSize(width: 720, height: 405))
        #expect(WindowSearch.previewSize(CGSize(width: 600, height: 1200), pixelScale: 1) == CGSize(width: 220, height: 440))
        #expect(WindowSearch.previewSize(CGSize(width: 120, height: 80), pixelScale: 2) == CGSize(width: 240, height: 160))
    }

    @Test func browsingReachesEveryMatch() {
        for count in [0, 1, 8, 9, 50] {
            for capacity in [1, 5, 8] {
                for selected in 0..<max(1, count) {
                    let range = WindowSearch.visibleRange(count: count, selected: selected, capacity: capacity)
                    #expect(range.count == min(count, capacity))
                    #expect(range.lowerBound >= 0 && range.upperBound <= count)
                    #expect(count == 0 || range.contains(selected))
                }
            }
        }
    }

    @Test func emptyQueryMatchesEverything() {
        #expect(WindowSearch.score("", in: ["Safari", "Docs"]) != nil)
    }

    @Test func lettersMustAppearInOrder() {
        #expect(WindowSearch.score("sfr", in: ["Safari"]) != nil)
        #expect(WindowSearch.score("rfs", in: ["Safari"]) == nil)
    }

    @Test func ignoresCaseAndSpaces() {
        #expect(WindowSearch.score("VS code", in: ["Visual Studio Code"]) != nil)
    }

    @Test func anyFieldCanMatch() {
        #expect(WindowSearch.score("readme", in: ["Xcode", "README.md — nook"]) != nil)
    }

    @Test func prefixBeatsScatteredLetters() {
        let prefix = WindowSearch.score("ter", in: ["Terminal"])!
        let scattered = WindowSearch.score("ter", in: ["The Archiver"])!
        #expect(prefix > scattered)
    }

    @Test func wordStartsBeatMiddles() {
        let starts = WindowSearch.score("vsc", in: ["Visual Studio Code"])!
        let middle = WindowSearch.score("vsc", in: ["Devscope"])!
        #expect(starts > middle)
    }

    @Test func rankKeepsOrderForTies() {
        let ranked = WindowSearch.rank("", items: ["a", "b", "c"]) { [$0] }
        #expect(ranked == ["a", "b", "c"])
    }

    @Test func rankPutsBestFirstAndDropsMisses() {
        let ranked = WindowSearch.rank("mail", items: ["Notes", "Gmail — Inbox", "Mail"]) { [$0] }
        #expect(ranked == ["Mail", "Gmail — Inbox"])
    }
}

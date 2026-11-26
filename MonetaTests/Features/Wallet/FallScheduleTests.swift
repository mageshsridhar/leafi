import Testing
@testable import Moneta

/// The per-frame fall lookups are indexed for speed; they must answer exactly as a plain scan of
/// the whole schedule would.
struct FallScheduleTests {
    private func scanPresence(ofLeaf index: Int, at time: Double) -> Double {
        guard let last = FallSchedule.falls.last(where: { $0.leaf == index && time >= $0.start }) else { return 1 }
        let back = last.start + last.duration + FallSchedule.regrowAfter
        return time < back ? 0 : min(1, (time - back) / FallSchedule.regrowFade)
    }

    private func scanActive(at time: Double) -> [Double] {
        FallSchedule.falls.filter { time >= $0.start && time < $0.start + $0.duration }.map(\.start)
    }

    private var times: [Double] { stride(from: 0.0, through: 900, by: 0.37).map { $0 } }

    @Test func presenceMatchesAFullScan() {
        for time in times {
            for leaf in NatureArt.looseLeaves.indices {
                #expect(FallSchedule.presence(ofLeaf: leaf, at: time) == scanPresence(ofLeaf: leaf, at: time),
                        "leaf \(leaf) at \(time)s")
            }
        }
    }

    @Test func activeFallsMatchAFullScan() {
        for time in times {
            #expect(FallSchedule.active(at: time).map(\.start) == scanActive(at: time), "at \(time)s")
        }
    }
}

import Testing
@testable import LumaKit

@Suite("Overview status reflects real data")
struct SystemStatusTests {
    @Test func normalPressureWithNothingToReview() {
        let s = SystemStatus.evaluate(pressure: .normal, reviewCount: 0, windowListReliable: true)
        #expect(s.level == .good)
        #expect(s.headline == "Everything looks good.")
        #expect(s.message == "Nothing needs your attention right now.")
    }

    @Test func normalPressureWithAppsToReview() {
        let s = SystemStatus.evaluate(pressure: .normal, reviewCount: 3, windowListReliable: true)
        #expect(s.level == .good)
        #expect(s.headline == "Your Mac is doing just fine.")
        #expect(s.message.contains("3 applications are running in the background"))
        #expect(SystemStatus.evaluate(pressure: .normal, reviewCount: 1, windowListReliable: true)
            .message.hasPrefix("One application is"))
    }

    @Test func pressureIsNeverDescribedAsFine() {
        for pressure in [MemoryPressure.warning, .critical] {
            for count in [0, 4] {
                let s = SystemStatus.evaluate(pressure: pressure, reviewCount: count, windowListReliable: true)
                #expect(s.level != .good)
                #expect(!s.headline.contains("fine") && !s.headline.contains("good"))
            }
        }
        #expect(SystemStatus.evaluate(pressure: .critical, reviewCount: 0, windowListReliable: true).level == .strained)
    }

    @Test func unknownPressureMakesNoHealthClaim() {
        let s = SystemStatus.evaluate(pressure: .unknown, reviewCount: 2, windowListReliable: true)
        #expect(s.level == .unknown)
        #expect(!s.headline.contains("fine") && !s.headline.contains("good"))
    }

    @Test func unreadableWindowListOverridesEverything() {
        let s = SystemStatus.evaluate(pressure: .normal, reviewCount: 0, windowListReliable: false)
        #expect(s.level == .unknown)
        #expect(s.message.contains("nothing is offered"))
    }

    @Test func neverPromisesSpeedOrFreedMemory() {
        let all = [MemoryPressure.normal, .warning, .critical, .unknown].flatMap { p in
            [0, 1, 5].map { SystemStatus.evaluate(pressure: p, reviewCount: $0, windowListReliable: true) }
        }
        for s in all {
            let text = (s.headline + " " + s.message).lowercased()
            #expect(!text.contains("faster") && !text.contains("speed") && !text.contains("free up") && !text.contains("will free"))
        }
    }
}

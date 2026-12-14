import Foundation
import Testing
@testable import JoyHarness

/// JOY_HARNESS_BENCHMARK=1 swift test -c release --filter PerformanceTests
/// Keep timings out of normal CI. The checksum makes changes in the workload visible.
@MainActor
struct PerformanceTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["JOY_HARNESS_BENCHMARK"] == "1"))
    func benchmark() throws {
        let config = Configuration().addingBuiltInMacros().addingBuiltInProfiles()
            .addingBuiltInHarnesses().addingBuiltInPhrases()
        let library = config.macros
        print("BENCH \(library.count) built-in macros")
        try measure("configuration validation", iterations: 5) {
            try config.validated().macros.count
        }
        var expanded = config
        for index in 0..<Configuration.customMacroLimit {
            let reference = ButtonMapping(action: .macro, macroID: library[index % library.count].id)
            expanded.macros.append(ActionMacro(name: "Custom \(index)", steps: [.init(mapping: reference)]))
        }
        let large = expanded
        try measure("configuration validation with 100 custom macros", iterations: 5) {
            try large.validated().macros.count
        }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        try ConfigurationImportPreview.encodeBackup(large).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        try measure("read and validate backup", iterations: 3) {
            try ConfigurationImportPreview.read(from: file).configuration.macros.count
        }
        try measure("plan all built-in macros", iterations: 5) {
            var events = 0
            for macro in library {
                events += try MacroExecutionPlan(macro, macros: library).events.count
            }
            return events
        }

        let suite = "JoyHarness.benchmark.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = DashboardModel(defaults: defaults, preview: true)
        let parent = try #require(library.first)
        measure("check nesting for all candidates", iterations: 5) {
            library.reduce(0) { $0 + (model.canNestMacro($1.id, in: parent.id) ? 1 : 0) }
        }
        try model.commitConfiguration(large)
        let custom = try #require(large.macros.last)
        var steps = custom.steps
        measure("edit and save nested macro", iterations: 3) {
            steps[0].delay = steps[0].delay == 0.25 ? 0.5 : 0.25
            return model.updateMacroSteps(steps, for: custom.id) ? 1 : 0
        }

        let engine = InputEngine(now: { 1 })
        let controller = JoyConProfile.all[1]
        let neutral = JoyConSnapshot(buttons: [], stick: .neutral, battery: 75, charging: false)
        var edges = 0
        engine.output = { _, _ in edges += 1 }
        engine.selectDevice("right", baseline: neutral)
        measure("1000 neutral reports", iterations: 20) {
            for _ in 0..<1000 { engine.receive(id: "right", profile: controller, snapshot: neutral) }
            return edges
        }
        measure("1000 button changes", iterations: 5) {
            let before = edges
            var snapshot = neutral
            snapshot.buttons = [.a]
            for _ in 0..<500 {
                engine.receive(id: "right", profile: controller, snapshot: snapshot)
                engine.receive(id: "right", profile: controller, snapshot: neutral)
            }
            return edges - before
        }
        edges = 0
        engine.setEnabled(false)
        measure("1000 paused reports", iterations: 10) {
            for _ in 0..<1000 { engine.receive(id: "right", profile: controller, snapshot: neutral) }
            return edges
        }
    }

    private func measure(_ label: String, iterations: Int, body: () throws -> Int) rethrows {
        let expected = try body()
        var samples = [Double]()
        for _ in 0..<9 {
            var checksum = 0
            let start = DispatchTime.now().uptimeNanoseconds
            for _ in 0..<iterations { checksum += try body() }
            let elapsed = DispatchTime.now().uptimeNanoseconds - start
            #expect(checksum == iterations * expected)
            samples.append(Double(elapsed) / Double(iterations) / 1_000)
        }
        print("BENCH \(label) median_us=\(samples.sorted()[4]) result=\(expected)")
    }
}

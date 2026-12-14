import Foundation
import Sparkle
import Testing
@testable import JoyHarness

@MainActor
struct AppUpdateTests {
    @Test func localAndSameVersionsDoNotOfferUpdates() throws {
        let older = try release(version: "0.1.0", build: "999")
        let same = try release(version: "0.1.1", build: "999")
        #expect(AppUpdateReleasePolicy.bestUpdate(in: [older], currentVersion: "0.1.1")
            === SUAppcastItem.empty())
        #expect(AppUpdateReleasePolicy.bestUpdate(in: [same], currentVersion: "0.1.1")
            === SUAppcastItem.empty())
    }

    @Test func newerDisplayVersionWinsRegardlessOfFeedOrder() throws {
        let next = try release(version: "0.1.10", build: "20")
        let latest = try release(version: "0.2.0", build: "1000")
        for items in [[latest, next], [next, latest]] {
            #expect(AppUpdateReleasePolicy.bestUpdate(
                in: items,
                currentVersion: "0.1.9"
            ) === latest)
        }
    }

    @Test func newestBuildWinsWithinTheSameRelease() throws {
        let first = try release(version: "0.2.0", build: "20")
        let second = try release(version: "0.2.0", build: "21")
        #expect(AppUpdateReleasePolicy.bestUpdate(
            in: [second, first],
            currentVersion: "0.1.9"
        ) === second)
    }

    @Test func configurationRequiresHTTPSAndEd25519PublicKey() {
        let key = Data(repeating: 7, count: 32).base64EncodedString()
        #expect(AppUpdateModel.hasValidConfiguration([
            "SUFeedURL": "https://example.com/appcast-arm64.xml",
            "SUPublicEDKey": key,
        ]))
        #expect(!AppUpdateModel.hasValidConfiguration([:]))
        #expect(!AppUpdateModel.hasValidConfiguration([
            "SUFeedURL": "http://example.com/appcast-arm64.xml",
            "SUPublicEDKey": key,
        ]))
        #expect(!AppUpdateModel.hasValidConfiguration([
            "SUFeedURL": "https://example.com/appcast-arm64.xml",
            "SUPublicEDKey": "placeholder",
        ]))
    }

    @Test func checksAreGatedAndSparklePreferencesStayInSync() {
        let driver = UpdateDriverStub()
        let model = AppUpdateModel()
        model.checkForUpdates()
        model.start(driver: driver)
        #expect(model.isConfigured)
        #expect(model.canCheckForUpdates)
        model.checkForUpdates()
        #expect(driver.checks == 1)
        #expect(!model.canCheckForUpdates)

        let checkedAt = Date(timeIntervalSince1970: 123)
        driver.lastUpdateCheckDate = checkedAt
        driver.canCheckForUpdates = true
        driver.onChange?()
        #expect(model.lastUpdateCheckDate == checkedAt)
        model.setAutomaticallyChecksForUpdates(true)
        #expect(driver.automaticallyChecksForUpdates)
        #expect(model.automaticallyChecksForUpdates)
    }

    @Test func startFailureCanBeRetried() {
        let failed = UpdateDriverStub()
        failed.startError = NSError(domain: "test", code: 1)
        let model = AppUpdateModel()
        model.start(driver: failed)
        #expect(!model.isConfigured)
        #expect(!model.canCheckForUpdates)
        #expect(model.errorMessage != nil)
        #expect(failed.onChange == nil)

        model.start(driver: UpdateDriverStub())
        #expect(model.isConfigured)
        #expect(model.canCheckForUpdates)
        #expect(model.errorMessage == nil)
    }

    @Test func prereleaseOptInPersistsIndependentlyOfScheduledChecks() throws {
        let suite = "JoyHarness.tests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let driver = UpdateDriverStub()
        let model = AppUpdateModel(defaults: defaults)
        model.start(driver: driver)
        #expect(!model.includesPrereleases)
        model.includesPrereleases = true
        #expect(driver.includesPrereleases)
        #expect(!driver.automaticallyChecksForUpdates)
        #expect(driver.checks == 0)

        let next = AppUpdateModel(defaults: defaults)
        let restarted = UpdateDriverStub()
        next.start(driver: restarted)
        #expect(restarted.includesPrereleases)
        next.setAutomaticallyChecksForUpdates(true)
        next.includesPrereleases = false
        #expect(restarted.automaticallyChecksForUpdates)
        #expect(!restarted.includesPrereleases)
        #expect(!AppUpdateModel(defaults: defaults).includesPrereleases)
    }

    @Test func prereleaseFilteringAndVersionOrdering() throws {
        let stable = try release(version: "0.4.1", build: "10")
        let beta = try release(version: "0.5.0-beta.1", build: "11", channel: "prerelease")
        let items = [beta, stable]
        #expect(AppUpdateReleasePolicy.bestUpdate(in: items, currentVersion: "0.4.0") === stable)
        #expect(AppUpdateReleasePolicy.bestUpdate(in: items, currentVersion: "0.4.0",
                                                  includesPrereleases: true) === beta)
        #expect(AppUpdateReleasePolicy.bestUpdate(in: items, currentVersion: "0.5.0-beta.1")
            === SUAppcastItem.empty())
        let versions = ["0.4.9", "0.5.0-alpha.1", "0.5.0-beta.2", "0.5.0-beta.10", "0.5.0-rc.1", "0.5.0"]
        for (old, new) in zip(versions, versions.dropFirst()) {
            #expect(AppUpdateReleasePolicy.compare(old, new) == .orderedAscending)
        }
        let final = try release(version: "0.5.0", build: "12")
        #expect(AppUpdateReleasePolicy.bestUpdate(in: [final], currentVersion: "0.5.0-rc.1") === final)
        #expect(AppUpdateReleasePolicy.bestUpdate(in: [beta], currentVersion: "0.5.0",
                                                  includesPrereleases: true) === SUAppcastItem.empty())
    }

    @Test func discoveryUsesOnlyPublishedTagsWithMatchingArchitecture() throws {
        let root = AppInfo.repository.appending(path: "releases")
        let arm = root.appending(path: "latest/download/appcast-arm64.xml")
        let intel = root.appending(path: "latest/download/appcast-x86_64.xml")
        let releases = Data("""
        [
          {"tag_name":"v0.5.0-beta.1","draft":false,"prerelease":true,"assets":[{"name":"appcast-arm64.xml"}]},
          {"tag_name":"v0.5.0","draft":false,"prerelease":false,"assets":[{"name":"appcast-x86_64.xml"}]},
          {"tag_name":"v0.6.0-rc.1","draft":true,"prerelease":true,"assets":[{"name":"appcast-arm64.xml"}]},
          {"tag_name":"v0.5.0-rc.1","draft":false,"prerelease":true,"assets":[{"name":"appcast-x86_64.xml"}]},
          {"tag_name":"v0.6.0","draft":false,"prerelease":true,"assets":[{"name":"appcast-arm64.xml"}]},
          {"tag_name":"v0.4.0","draft":false,"prerelease":false,"assets":[{"name":"appcast-arm64.xml"}]}
        ]
        """.utf8)
        #expect(try AppUpdateFeed.prereleaseURL(for: arm, releases: releases)
            == root.appending(path: "download/v0.5.0-beta.1/appcast-arm64.xml"))
        #expect(try AppUpdateFeed.prereleaseURL(for: intel, releases: releases) == nil)
        #expect(try AppUpdateFeed.prereleaseURL(for: arm, releases: Data("[]".utf8)) == nil)
    }

    private func release(version: String, build: String, channel: String? = nil) throws -> SUAppcastItem {
        var fields: [String: Any] = [
            "sparkle:version": build,
            "sparkle:shortVersionString": version,
            "enclosure": ["url": "https://example.com/JoyHarness-\(version).dmg"],
        ]
        fields["sparkle:channel"] = channel
        return try #require(SUAppcastItem(dictionary: fields))
    }
}

@MainActor
private final class UpdateDriverStub: AppUpdateDriving {
    var canCheckForUpdates = true
    var automaticallyChecksForUpdates = false
    var includesPrereleases = false
    var lastUpdateCheckDate: Date?
    var onChange: (() -> Void)?
    var onError: ((String) -> Void)?
    var checks = 0
    var startError: Error?

    func start() throws {
        if let startError { throw startError }
    }

    func checkForUpdates() {
        checks += 1
        canCheckForUpdates = false
        onChange?()
    }
}

import CodexQuotaCore
import CodexQuotaRuntime
import Foundation
import Testing

struct AntigravityQuotaTests {
    @Test
    func projectsPrimaryGeminiPoolAndSecondaryPools() throws {
        let fixtureURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "Fixtures/antigravity/usage-sample.json")
        let response = try JSONDecoder().decode(
            AntigravityUsageResponse.self,
            from: Data(contentsOf: fixtureURL)
        )
        let capturedAt = Date(timeIntervalSince1970: 1_796_800_000)
        let snapshot = AntigravityQuotaProjection.project(response, capturedAt: capturedAt)

        #expect(snapshot.groups.count == 2)
        #expect(snapshot.primaryGroup?.displayName == "Gemini")
        #expect(snapshot.primaryGroup?.isPrimary == true)
        #expect(snapshot.primaryMinimumBucket?.id == "gemini-5h")
        #expect(snapshot.primaryMinimumBucket?.remainingPercent == 67)
        #expect(snapshot.primaryMinimumBucket?.windowDurationMinutes == 300)
        #expect(snapshot.primaryGroup?.orderedBuckets.map(\.id) == ["gemini-5h", "gemini-weekly"])
        #expect(snapshot.primaryGroup?.orderedBuckets.map(\.remainingPercent) == [67, 92])

        #expect(snapshot.secondaryGroups.count == 1)
        #expect(snapshot.secondaryGroups.first?.displayName == "Claude & GPT")
        #expect(snapshot.secondaryGroups.first?.remainingPercent == 100)
        // Epoch sentinel 1970-01-01T00:00:00Z is treated as unset.
        #expect(snapshot.secondaryGroups.first?.orderedBuckets.allSatisfy { $0.resetsAt == nil } == true)
    }

    @Test
    func clampsOutOfRangeFractionsAndTieBreaksShorterWindowFirst() {
        let response = AntigravityUsageResponse(
            status: "SUCCESS",
            command: AntigravityUsageCommand(
                name: "usage",
                data: AntigravityUsageData(groups: [
                    AntigravityUsageGroupDTO(
                        name: "Gemini Models",
                        buckets: [
                            AntigravityUsageBucketDTO(
                                id: "gemini-weekly",
                                window: "weekly",
                                remainingFraction: 0.5
                            ),
                            AntigravityUsageBucketDTO(
                                id: "gemini-5h",
                                window: "5h",
                                remainingFraction: 0.5
                            ),
                            AntigravityUsageBucketDTO(
                                id: "gemini-over",
                                window: "extra",
                                remainingFraction: 1.8
                            ),
                            AntigravityUsageBucketDTO(
                                id: "gemini-under",
                                window: "under",
                                remainingFraction: -0.2
                            ),
                        ]
                    ),
                ])
            )
        )
        let snapshot = AntigravityQuotaProjection.project(response, capturedAt: .distantPast)
        let byID = Dictionary(
            uniqueKeysWithValues: (snapshot.primaryGroup?.buckets ?? []).map { ($0.id, $0.remainingPercent) }
        )
        #expect(byID["gemini-over"] == 100)
        #expect(byID["gemini-under"] == 0)

        let tieResponse = AntigravityUsageResponse(
            status: "SUCCESS",
            command: AntigravityUsageCommand(
                name: "usage",
                data: AntigravityUsageData(groups: [
                    AntigravityUsageGroupDTO(
                        name: "Gemini Models",
                        buckets: [
                            AntigravityUsageBucketDTO(id: "gemini-weekly", window: "weekly", remainingFraction: 0.5),
                            AntigravityUsageBucketDTO(id: "gemini-5h", window: "5h", remainingFraction: 0.5),
                        ]
                    ),
                ])
            )
        )
        let tieSnapshot = AntigravityQuotaProjection.project(tieResponse, capturedAt: .distantPast)
        #expect(tieSnapshot.primaryMinimumBucket?.id == "gemini-5h")
    }

    @Test
    func providerPresentationPolicyHandlesSingleAndDualSlots() {
        #expect(
            QuotaProviderPresentationPolicy.initialSelectedProvider(
                saved: .codex,
                codexRunning: false,
                antigravityRunning: true
            ) == .antigravity
        )
        #expect(
            QuotaProviderPresentationPolicy.initialSelectedProvider(
                saved: .antigravity,
                codexRunning: true,
                antigravityRunning: false
            ) == .codex
        )
        #expect(
            QuotaProviderPresentationPolicy.initialSelectedProvider(
                saved: .antigravity,
                codexRunning: true,
                antigravityRunning: true
            ) == .antigravity
        )
        #expect(
            QuotaProviderPresentationPolicy.providerAfterAppTermination(
                current: .codex,
                codexRunning: false,
                antigravityRunning: true
            ) == .antigravity
        )
        #expect(
            QuotaProviderPresentationPolicy.resolvedSingleSlotProvider(
                selected: .codex,
                codexRunning: false,
                antigravityRunning: true
            ) == .codex
        )

        #expect(
            QuotaProviderPresentationPolicy.showsCodexSlot(
                showsMenuBar: true,
                displayMode: .dualSlot,
                codexRunning: false,
                antigravityRunning: true
            ) == false
        )
        #expect(
            QuotaProviderPresentationPolicy.showsAntigravitySlot(
                showsMenuBar: true,
                displayMode: .dualSlot,
                antigravityRunning: true
            ) == true
        )
        #expect(
            QuotaProviderPresentationPolicy.showsAntigravitySlot(
                showsMenuBar: true,
                displayMode: .singleSlot,
                antigravityRunning: true
            ) == false
        )
    }

    @Test
    func antigravityRefreshCoordinatorPreservesCacheOnFailure() async throws {
        let dir = FileManager.default.temporaryDirectory
            .appending(path: "agy-quota-test-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = FileAntigravitySnapshotStore(directoryURL: dir)
        let initialSnapshot = AntigravityQuotaSnapshot(
            capturedAt: Date(timeIntervalSince1970: 1_796_800_000),
            groups: [
                AntigravityModelGroup(
                    id: "gemini",
                    displayName: "Gemini",
                    rawName: "Gemini Models",
                    isPrimary: true,
                    buckets: [
                        AntigravityQuotaBucket(
                            id: "gemini-5h",
                            windowKey: "5h",
                            windowDurationMinutes: 300,
                            remainingPercent: 67,
                            resetsAt: nil
                        ),
                    ]
                ),
            ]
        )
        try await store.saveState(AntigravityStoreState(snapshot: initialSnapshot, failure: nil))

        struct FailingReader: AntigravityQuotaReading {
            func readUsage() async throws -> AntigravityUsageResponse {
                throw AntigravityReadError.timedOut
            }
        }

        let coordinator = AntigravityRefreshCoordinator(reader: FailingReader(), store: store)
        let result = await coordinator.refresh(intent: .automatic)
        #expect(result.snapshot == initialSnapshot)
        #expect(result.failure?.category == .timedOut)

        let reloaded = try await store.loadState()
        #expect(reloaded.snapshot == initialSnapshot)
        #expect(reloaded.failure?.category == .timedOut)
    }
}

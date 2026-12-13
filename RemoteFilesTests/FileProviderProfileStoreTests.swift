import Foundation
import XCTest
@testable import RemoteFiles

final class FileProviderProfileStoreTests: XCTestCase {
    private let signedGroup = "group.com.oexi.RemoteFiles"

    func testSignedGroupIsTheOnlyCandidateWithoutReSigningInfo() {
        XCTAssertEqual(
            FileProviderProfileStore.appGroupCandidates(infoDictionary: [:]),
            [signedGroup]
        )
        XCTAssertEqual(
            FileProviderProfileStore.appGroupCandidates(infoDictionary: nil),
            [signedGroup]
        )
    }

    func testRenamedAltStoreGroupContainingTheSignedGroupWins() {
        let renamed = "group.com.oexi.RemoteFiles.ABCDE12345"
        let info: [String: Any] = ["ALTAppGroups": [renamed, "group.com.example.Unrelated"]]
        XCTAssertEqual(
            FileProviderProfileStore.appGroupCandidates(infoDictionary: info),
            [renamed, signedGroup]
        )
    }

    func testShortestMatchingAltStoreGroupComesFirst() {
        let longer = "group.com.oexi.RemoteFiles.ABCDE12345"
        let shorter = "group.com.oexi.RemoteFiles.XY"
        let info: [String: Any] = ["ALTAppGroups": [longer, shorter]]
        XCTAssertEqual(
            FileProviderProfileStore.appGroupCandidates(infoDictionary: info),
            [shorter, longer, signedGroup]
        )
    }

    func testExtensionDocumentGroupIsACandidateAheadOfTheSignedGroup() {
        let documentGroup = "group.com.oexi.RemoteFiles.ABCDE12345"
        let info: [String: Any] = [
            "NSExtension": [
                "NSExtensionAttributes": [
                    "NSExtensionFileProviderDocumentGroup": documentGroup
                ]
            ]
        ]
        XCTAssertEqual(
            FileProviderProfileStore.appGroupCandidates(infoDictionary: info),
            [documentGroup, signedGroup]
        )
    }

    func testDuplicateCandidatesAreRemoved() {
        let info: [String: Any] = [
            "ALTAppGroups": [signedGroup],
            "NSExtension": [
                "NSExtensionAttributes": [
                    "NSExtensionFileProviderDocumentGroup": signedGroup
                ]
            ]
        ]
        XCTAssertEqual(
            FileProviderProfileStore.appGroupCandidates(infoDictionary: info),
            [signedGroup]
        )
    }
}

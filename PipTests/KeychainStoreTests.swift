//
//  KeychainStoreTests.swift
//  PipTests
//

import Testing
@testable import Pip

@MainActor
struct KeychainStoreTests {

    /// Uses its own service name, so it never touches the real key.
    @Test func roundTripWithADummyKey() throws {
        let store = KeychainStore(service: "io.github.hoatinh-le.pip.tests")
        try store.delete(.anthropic)
        #expect(store.read(.anthropic) == nil)

        try store.save("sk-ant-DUMMY-roundtrip-1111", for: .anthropic)
        #expect(store.read(.anthropic) == "sk-ant-DUMMY-roundtrip-1111")

        try store.save("sk-ant-DUMMY-roundtrip-2222", for: .anthropic)
        #expect(store.read(.anthropic) == "sk-ant-DUMMY-roundtrip-2222")

        try store.delete(.anthropic)
        #expect(store.read(.anthropic) == nil)
    }
}

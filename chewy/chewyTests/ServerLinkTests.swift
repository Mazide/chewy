import Foundation
import Testing

@testable import chewy

struct ServerLinkTests {
    @Test func readsTheLineOfThePhoneLauncher() throws {
        let link = try #require(ServerLink(line: "  https://Mac.Example.ts.net:8444/#token=AbC_def-0123456789  \n"))
        #expect(link.base.absoluteString == "https://mac.example.ts.net:8444")
        #expect(link.token == "AbC_def-0123456789")
        #expect(link.name == "mac.example.ts.net")
        // What is kept reads back as the same link.
        #expect(link.line == "https://mac.example.ts.net:8444/#token=AbC_def-0123456789")
        #expect(ServerLink(line: link.line) == link)
    }

    @Test func aServerOnThisComputerNeedsNeitherTLSNorToken() throws {
        let link = try #require(ServerLink(line: "http://127.0.0.1:8787"))
        #expect(link.base.absoluteString == "http://127.0.0.1:8787")
        #expect(link.token == nil)
        #expect(link.line == "http://127.0.0.1:8787")
        #expect(ServerLink(line: "http://localhost:8787/")?.base.absoluteString == "http://localhost:8787")
    }

    @Test(arguments: [
        "",
        "mac.example.ts.net:8444",
        // Photos and the token would travel in the open.
        "http://mac.example.ts.net:8444/#token=AbC_def-0123456789",
        "http://192.168.1.20:8787",
        "ftp://127.0.0.1:8787",
        // Only the address of the server: no path, query or sign-in of its own.
        "https://mac.example.ts.net:8444/v1/#token=AbC_def-0123456789",
        "https://mac.example.ts.net:8444/?token=AbC_def-0123456789",
        "https://user:word@mac.example.ts.net:8444/",
        // A token that could end a header early, or is too short to be one.
        "https://mac.example.ts.net:8444/#token=short",
        "https://mac.example.ts.net:8444/#token=AbC def 0123456789",
        "https://mac.example.ts.net:8444/#AbC_def-0123456789",
    ])
    func refusesWhatIsNotSuchALine(_ line: String) {
        #expect(ServerLink(line: line) == nil)
    }
}

import XCTest

final class ReadmeSnippetsTests: XCTestCase {

  /// Every Swift block of the README and of the credit engine guide must be in ReadmeSnippets.swift
  /// verbatim, so compiling the test target proves the guides compile. Manifest fragments
  /// (`// Package.swift`) are skipped.
  func testEveryReadmeSwiftBlockIsCompiled() throws {
    let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    let snippets = try String(contentsOf: tests.appendingPathComponent("ReadmeSnippets.swift"), encoding: .utf8)

    for (guide, count) in [("README.md", 4), ("CREDIT_ENGINE.md", 3)] {
      let text = try String(contentsOf: tests.appendingPathComponent("../../\(guide)"), encoding: .utf8)
      let blocks = text.components(separatedBy: "```swift\n").dropFirst()
        .compactMap { $0.components(separatedBy: "\n```").first }
        .filter { !$0.hasPrefix("// Package.swift") }

      XCTAssertEqual(blocks.count, count, guide)
      for block in blocks {
        XCTAssertTrue(snippets.contains(block), "\(guide) block missing from ReadmeSnippets.swift:\n\(block)")
      }
    }
  }
}

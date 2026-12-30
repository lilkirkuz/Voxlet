import Foundation

@main struct UpdateTests {
  static func main() async throws {
    let sha = "sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    func release(_ v: String, _ tag: String? = nil, _ pre: Bool = false,
                 _ draft: Bool = false, _ digest: String? = nil) -> MacRelease {
      .init(tag_name: tag ?? "v" + v, draft: draft, prerelease: pre,
            assets: [.init(name:"Voxlet-\(v)-arm64.dmg",digest:digest ?? sha,size:3)])
    }
    let chosen = try MacRelease.latest([
      release("1.2.9"), release("1.2.10"), release("2.0","windows-v2.0"),
      release("3.0",nil,true), release("3.1",nil,false,true),
      release("4.0",nil,false,false,"bad"), release("8.0","v9.0")
    ])
    precondition(chosen.version == "1.2.10")
    precondition(chosen.url.host == "github.com")
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at:url) }
    try Data("abc".utf8).write(to:url)
    try chosen.verify(url)
    try Data("abd".utf8).write(to:url)
    do { try chosen.verify(url); fatalError("Bad digest accepted") } catch is Failure {}
    print("PASS stable macOS, numeric ordering, wrong platform, draft, prerelease, digest")
    if CommandLine.arguments.contains("--live") {
      let update = try await MacRelease.lookup()
      print(update.url.absoluteString)
      let file = try await update.fetch()
      defer { try? FileManager.default.removeItem(at:file) }
      print("PASS GitHub DMG SHA256",update.version)
    }
  }
}

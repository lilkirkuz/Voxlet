import CryptoKit
import SwiftUI

struct MacRelease: Decodable {
  struct Asset: Decodable {
    let name: String
    let digest: String?
    let size: Int
  }
  let tag_name: String
  let draft, prerelease: Bool
  let assets: [Asset]

  struct Download {
    let version: String
    let asset: Asset
    var url: URL {
      URL(string: "https://github.com/lilkirkuz/Voxlet/releases/download/v\(version)/\(asset.name)")!
    }
    func verify(_ file: URL) throws {
      let data = try Data(contentsOf: file, options: .mappedIfSafe)
      let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
      guard data.count == asset.size, asset.digest == "sha256:" + hash else {
        throw Failure("Контрольная сумма не совпала. Повтори загрузку с GitHub.")
      }
    }
    func fetch() async throws -> URL {
      let (tmp, response) = try await URLSession.shared.download(from: url)
      defer { try? FileManager.default.removeItem(at: tmp) }
      guard (response as? HTTPURLResponse)?.statusCode == 200 else {
        throw Failure("Не удалось скачать обновление. Повтори попытку позже.")
      }
      try verify(tmp)
      let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
      let destination = folder.appendingPathComponent(asset.name)
      try FileManager.default.moveItem(at: tmp, to: destination)
      return destination
    }
  }

  static func latest(_ releases: [MacRelease]) throws -> Download {
    let candidates: [Download] = releases.compactMap { release in
      guard !release.draft, !release.prerelease,
        release.tag_name.wholeMatch(of: #/^v[0-9]+\.[0-9]+(?:\.[0-9]+)?$/#) != nil
      else { return nil }
      let version = String(release.tag_name.dropFirst())
      guard let asset = release.assets.first(where: { $0.name == "Voxlet-\(version)-arm64.dmg" }),
        (1...250_000_000).contains(asset.size),
        asset.digest?.wholeMatch(of: #/^sha256:[a-f0-9]{64}$/#) != nil
      else { return nil }
      return Download(version: version, asset: asset)
    }
    guard let newest = candidates.max(by: {
      $0.version.compare($1.version, options: .numeric) == .orderedAscending
    }) else { throw Failure("Не найден проверяемый релиз для Mac.") }
    return newest
  }

  static func lookup() async throws -> Download {
    let url = URL(string: "https://api.github.com/repos/lilkirkuz/Voxlet/releases?per_page=100")!
    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
    request.setValue("Voxlet-macOS", forHTTPHeaderField: "User-Agent")
    let (data, response) = try await URLSession.shared.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else {
      throw Failure("GitHub недоступен. Повтори проверку позже.")
    }
    return try latest(JSONDecoder().decode([MacRelease].self, from: data))
  }
}

@MainActor final class UpdateCenter: ObservableObject {
  static let shared = UpdateCenter()
  let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.2.4"
  @Published private(set) var available: MacRelease.Download?
  @Published private(set) var status = "Проверка через GitHub"
  @Published private(set) var working = false
  func check() async {
    guard !working else { return }
    working = true
    defer { working = false }
    status = "Проверяю обновления…"
    do {
      let result = try await MacRelease.lookup()
      available = result.version.compare(current, options: .numeric) == .orderedDescending ? result : nil
      status = available == nil ? "Установлена актуальная версия" : "Доступна версия " + result.version
    } catch { status = error.localizedDescription }
  }
  func download() async {
    guard let available, !working else { return }
    working = true
    defer { working = false }
    status = "Загружаю и проверяю DMG…"
    do {
      let file = try await available.fetch()
      guard NSWorkspace.shared.open(file) else { throw Failure("Не удалось открыть DMG.") }
      status = "Заверши Voxlet и перетащи новую версию в «Программы»."
    } catch { status = error.localizedDescription }
  }
}

struct UpdateCard: View {
  @ObservedObject var updates = UpdateCenter.shared
  @AppStorage("checkUpdatesOnLaunch") private var automatic = false
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text("Voxlet " + updates.current).font(.headline)
          Text(updates.status).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        Spacer()
        if updates.working { ProgressView().controlSize(.small) }
        if updates.available != nil {
          Button("Обновить") { Task { await updates.download() } }
            .buttonStyle(.borderedProminent).disabled(updates.working)
        }
        Button("Проверить обновления") { Task { await updates.check() } }.disabled(updates.working)
      }
      Divider()
      Toggle("Проверять обновления при запуске", isOn: $automatic).toggleStyle(.switch)
      if updates.available != nil {
        Text("Откроется проверенный DMG. При замене локально подписанной сборки macOS может повторно запросить разрешения.")
          .hint()
      }
      Link("Все версии на GitHub", destination: URL(string: "https://github.com/lilkirkuz/Voxlet/releases")!)
    }.block()
  }
}

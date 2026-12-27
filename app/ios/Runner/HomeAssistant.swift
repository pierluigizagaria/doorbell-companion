import Foundation
import Network
import Security

typealias JSON = [String: Any]

/// Only show messages the app controls. System and server errors can include URLs or credentials.
protocol DoorbellUserError: LocalizedError {}

func userMessage(for error: Error, fallback: String? = nil) -> String {
  if let message = (error as? DoorbellUserError)?.errorDescription { return message }
  if isHomeAssistantTransportError(error) { return localized("nativeReachFailed") }
  return fallback ?? localized("nativeConnectionFailed")
}

struct DoorbellCompanionError: DoorbellUserError {
  var errorDescription: String?
  init(_ message: String) { errorDescription = message }
}

struct HAAuthRejectedError: DoorbellUserError {
  var errorDescription: String? { localized("nativeSignInAgain") }
}

struct HARefreshRejectedError: DoorbellUserError {
  var errorDescription: String? { localized("nativeSignInAgain") }
}

struct HARefreshFailedError: DoorbellUserError {
  let retryable: Bool
  var errorDescription: String? { localized("nativeRefreshSignInFailed") }
}

struct HAWebSocketUnavailableError: DoorbellUserError {
  var errorDescription: String? { localized("nativeReachFailed") }
}

func isHomeAssistantTransportError(_ failure: Error) -> Bool {
  let error = failure as NSError
  if error.domain == NSPOSIXErrorDomain {
    return [ECONNABORTED, ECONNRESET, ENOTCONN, EPIPE, ETIMEDOUT, ENETDOWN, ENETUNREACH, EHOSTUNREACH]
      .contains(Int32(error.code))
  }
  guard error.domain == NSURLErrorDomain else { return false }
  return [URLError.timedOut, .cannotFindHost, .cannotConnectToHost, .networkConnectionLost,
          .dnsLookupFailed, .notConnectedToInternet, .resourceUnavailable, .dataNotAllowed]
    .contains(URLError.Code(rawValue: error.code))
}

struct HAHTTPError: DoorbellUserError {
  let status: Int
  var errorDescription: String? { localized("nativeHttpError", String(status)) }
}

/// A Home Assistant entity that can be triggered with one tap from the call screen.
struct HAAction: Codable {
  static let domains: Set<String> = ["lock", "cover", "light", "switch", "button", "input_button", "script", "automation"]

  let entityId: String
  let name: String
  /// Whether a lock supports the `lock.open` service (LockEntityFeature.OPEN).
  let supportsOpen: Bool
  var homeIcon: String?

  private static let glyphs: [String: String] = {
    guard let url = Bundle.main.privateFrameworksURL?
      .appendingPathComponent("App.framework/flutter_assets/assets/fonts/mdi.json"),
          let data = try? Data(contentsOf: url) else { return [:] }
    return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
  }()

  var mdiGlyph: String? { homeIcon.flatMap { Self.glyphs[$0] } }

  var domain: String { String(entityId.split(separator: ".").first ?? "") }
  var flutterValue: JSON {
    var value: JSON = ["entityId": entityId, "name": name, "domain": domain]
    value["mdiGlyph"] = mdiGlyph
    return value
  }

  /// The Home Assistant service that triggers this entity with a single tap.
  var service: (domain: String, name: String) {
    switch domain {
    case "lock": ("lock", supportsOpen ? "open" : "unlock")
    case "cover": ("cover", "open_cover")
    case "light", "switch", "automation": (domain, "toggle")
    case "button", "input_button": (domain, "press")
    default: ("script", "turn_on")
    }
  }

  func serviceData(for bell: Doorbell) -> JSON {
    var data: JSON = ["entity_id": entityId]
    if domain == "script" {
      data["variables"] = ["camera_entity_id": bell.camera, "doorbell_name": bell.name]
    }
    return data
  }

  static func discover(states: [JSON]) -> [HAAction] {
    states.compactMap { state in
      guard let id = state["entity_id"] as? String,
            domains.contains(String(id.split(separator: ".").first ?? "")) else { return nil }
      let attributes = state["attributes"] as? JSON
      let features = attributes?["supported_features"] as? Int ?? 0
      return HAAction(entityId: id, name: attributes?["friendly_name"] as? String ?? id,
                      supportsOpen: features & 1 != 0, homeIcon: attributes?["icon"] as? String)
    }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
  }
}

/// One of a doorbell's camera entities that plays live video, with a rough quality rank.
struct StreamCamera: Codable, Equatable {
  let camera: String
  let rank: Int
  var talkback = false
  var dataChannel: String?
}

/// Picks the camera entity to stream for a doorbell. Integrations often expose a doorbell as several
/// cameras: UniFi Protect as high, medium and low channels, Reolink as clear, balanced and fluent
/// streams, the SwitchBot integration as a light and an HD one.
enum StreamChoice {
  static let high = 3
  static let medium = 2
  static let low = 1

  // Words integrations put in stream names: UniFi Protect, Reolink, ONVIF profiles (Dahua,
  // Hikvision, Amcrest), Tapo and others. Resolutions such as 1080p count too.
  private static let highWords: Set<String> = [
    "high", "main", "mainstream", "clear", "hd", "fhd", "qhd", "uhd", "hq", "2k", "4k", "5k", "8k",
  ]
  private static let lowWords: Set<String> = ["low", "sub", "substream", "minor", "fluent", "sd", "lq", "lowres"]
  private static let ignored: Set<String> = ["package", "snapshot", "snapshots"]

  private static func tokens(_ names: String...) -> Set<String> {
    Set(names.flatMap { $0.lowercased().split(whereSeparator: { !($0.isASCII && ($0.isLetter || $0.isNumber)) }) }
      .map(String.init))
  }

  /// A quality rank from the words that tell a camera apart, higher for sharper video. Nil for cameras
  /// that aren't the doorbell's live view, such as a package camera or a snapshot entity. UniFi Protect
  /// numbers its channels in the unique ID: 0 high, 1 medium, 2 low, 3 package.
  private static func rank(words: Set<String>, uniqueID: String) -> Int? {
    let unique = uniqueID.lowercased()
    if !words.isDisjoint(with: ignored) || unique.hasSuffix("_3") { return nil }
    let lines = words.compactMap { word -> Int? in
      guard word.hasSuffix("p"), (4...5).contains(word.count) else { return nil }
      return Int(word.dropLast())
    }
    if unique.hasSuffix("_0") || !words.isDisjoint(with: highWords) || lines.contains(where: { $0 >= 1000 }) {
      return high
    }
    if unique.hasSuffix("_2") || !words.isDisjoint(with: lowWords) || lines.contains(where: { $0 < 600 }) {
      return low
    }
    return medium
  }

  /// The rank of a camera on its own, from all of its names.
  static func rank(camera: String, uniqueID: String, translationKey: String = "") -> Int? {
    rank(words: tokens(camera, uniqueID, translationKey), uniqueID: uniqueID)
  }

  /// The live cameras of one device. Words every camera shares, such as the device name in "Main door",
  /// say nothing about quality and are ignored. The doorbell's own camera always stays.
  static func streams(_ entities: [JSON], camera: String) -> [StreamCamera] {
    let named = entities.compactMap { entity -> (String, String, Set<String>)? in
      guard let id = entity["entity_id"] as? String else { return nil }
      let unique = entity["unique_id"] as? String ?? ""
      return (id, unique, tokens(id, unique, entity["translation_key"] as? String ?? ""))
    }
    let shared = named.count > 1 ? named.map(\.2).dropFirst().reduce(named[0].2) { $0.intersection($1) } : []
    return named.compactMap { id, unique, words in
      let rank = rank(words: words.subtracting(shared), uniqueID: unique) ?? (id == camera ? medium : nil)
      return rank.map { StreamCamera(camera: id, rank: $0) }
    }
  }

  /// The stream to open. Cameras with two-way audio come first, so the visitor can be answered even
  /// when only a lighter stream can talk. Among the rest, `metered` false gets the sharpest stream and
  /// true the lightest (the caller passes what speed measurements say, or whether the network is
  /// metered); nil keeps `fallback`, the camera discovery picked for the doorbell.
  static func pick(_ streams: [StreamCamera], fallback: String, metered: Bool?, quality: String) -> String {
    let talking = streams.filter(\.talkback)
    let candidates = talking.isEmpty ? streams : talking
    guard let sharpest = candidates.map(\.rank).max(), let lightest = candidates.map(\.rank).min() else {
      return fallback
    }
    let light: Bool
    switch quality {
    case "high": light = false
    case "light": light = true
    default:
      guard let metered else {
        return candidates.first { $0.camera == fallback }?.camera
          ?? candidates.first { $0.rank == sharpest }!.camera
      }
      light = metered
    }
    let best = candidates.filter { $0.rank == (light ? lightest : sharpest) }
    // Among equals keep the doorbell's own camera, then discovery order.
    return (best.first { $0.camera == fallback } ?? best[0]).camera
  }
}

/// Whether the current network costs money, for picking a doorbell stream.
final class NetworkCost: @unchecked Sendable {
  static let shared = NetworkCost()
  private let monitor = NWPathMonitor()

  private init() {
    monitor.start(queue: DispatchQueue(label: "nl.niek.doorbellcompanion.network-cost"))
  }

  /// True on mobile data, a hotspot or Low Data Mode, false on Wi-Fi or Ethernet, nil when offline.
  var metered: Bool? {
    let path = monitor.currentPath
    guard path.status == .satisfied else { return nil }
    return path.isExpensive || path.isConstrained
  }

  /// Names the network in use, so speeds learnt at home don't apply to a café. Wi-Fi and Ethernet
  /// are told apart by their gateway; mobile data counts as one network.
  var key: String? {
    let path = monitor.currentPath
    guard path.status == .satisfied else { return nil }
    if path.usesInterfaceType(.cellular) { return "cellular" }
    let transport = path.usesInterfaceType(.wifi) ? "wifi" : path.usesInterfaceType(.wiredEthernet) ? "ethernet" : "other"
    return "\(transport):\(path.gateways.first.map { "\($0)" } ?? "?")"
  }
}

/// What the app has learnt about video on one network: how fast a snapshot downloaded from Home
/// Assistant, and when the sharpest stream last played smoothly or stalled. The download covers the
/// whole path a call takes, so away from home it includes the home connection's upload.
struct NetworkHistory: Codable, Equatable {
  var probeKbps: Int?
  var probeAt: Double = 0
  var smoothAt: Double = 0
  var stalledAt: Double = 0
  var seenAt: Double = 0
}

/// Picks between a doorbell's sharpest and lightest stream from measured speed and past calls.
enum StreamSpeed {
  static let stallMemory: Double = 30 * 60
  static let smoothMemory: Double = 7 * 24 * 3600
  static let probeMemory: Double = 15 * 60
  static let defaultSharpKbps = 4_000
  static let margin = 1.5
  static let minProbeBytes = 16 * 1024
  private static let networksKey = "streamNetworks"
  private static let bitratesKey = "streamBitrates"
  private static let maxNetworks = 20

  /// True for the sharpest stream, false for the lightest, nil when nothing is known.
  ///
  /// A snapshot download is a lower bound on speed (a short transfer never reaches full speed), so it
  /// can prove a network fast enough but never too slow. Playing the sharp stream is the real test: a
  /// stall sends this network to the light stream for a while, smooth playback keeps it on the sharp one.
  static func wantsSharp(_ history: NetworkHistory?, sharpKbps: Int?, now: Double) -> Bool? {
    guard let history else { return nil }
    if history.stalledAt > 0, now - history.stalledAt < stallMemory { return false }
    if let probe = history.probeKbps, now - history.probeAt < probeMemory,
       Double(probe) >= Double(sharpKbps ?? defaultSharpKbps) * margin {
      return true
    }
    if history.smoothAt > 0, now - history.smoothAt < smoothMemory { return true }
    return nil
  }

  /// Download speed of `bytes` read in `millis` after the response headers, or nil if too small to tell.
  static func probeKbps(bytes: Int, millis: Int) -> Int? {
    guard bytes >= minProbeBytes else { return nil }
    return min(1_000_000, bytes * 8 / max(1, millis))
  }

  static func history(_ key: String) -> NetworkHistory? { networks()[key] }

  static func recordProbe(_ kbps: Int) {
    update { entry, now in
      // Keep the faster of two downloads close together; both are lower bounds.
      let recent = now - entry.probeAt < probeMemory
      entry.probeKbps = recent ? max(kbps, entry.probeKbps ?? 0) : kbps
      entry.probeAt = now
    }
  }

  static func recordSmooth() { update { entry, now in entry.smoothAt = now } }

  static func recordStall() {
    update { entry, now in
      entry.stalledAt = now
      entry.smoothAt = 0
    }
  }

  static func bitrate(_ camera: String) -> Int? {
    (UserDefaults.standard.dictionary(forKey: bitratesKey)?[camera] as? Int).flatMap { $0 > 0 ? $0 : nil }
  }

  static func recordBitrate(_ camera: String, kbps: Int) {
    var all = UserDefaults.standard.dictionary(forKey: bitratesKey) ?? [:]
    let previous = all[camera] as? Int ?? 0
    // Smooth over scenes that compress well or badly.
    all[camera] = previous > 0 ? (previous * 3 + kbps) / 4 : kbps
    UserDefaults.standard.set(all, forKey: bitratesKey)
  }

  private static func networks() -> [String: NetworkHistory] {
    guard let data = UserDefaults.standard.data(forKey: networksKey),
          let decoded = try? JSONDecoder().decode([String: NetworkHistory].self, from: data) else { return [:] }
    return decoded
  }

  private static func update(_ change: (inout NetworkHistory, Double) -> Void) {
    guard let key = NetworkCost.shared.key else { return }
    var all = networks()
    let now = Date().timeIntervalSince1970
    var entry = all[key] ?? NetworkHistory()
    change(&entry, now)
    entry.seenAt = now
    all[key] = entry
    // Forget the networks seen longest ago.
    if all.count > maxNetworks {
      for old in all.sorted(by: { $0.value.seenAt < $1.value.seenAt }).prefix(all.count - maxNetworks) {
        all[old.key] = nil
      }
    }
    if let data = try? JSONEncoder().encode(all) { UserDefaults.standard.set(data, forKey: networksKey) }
  }
}

/// Follows a playing stream from receiver stats sampled every few seconds: its bitrate, whether it
/// played smoothly for a while, and whether frames stopped arriving although the call is connected.
struct VideoHealth {
  enum Event: Equatable { case bitrate, smooth, stall }

  var stallSeconds: Double = 4
  var smoothSeconds: Double = 20
  var bitrateSeconds: Double = 10
  private(set) var kbps = 0
  private var lastBytes: Int64 = 0
  private var lastFrames: Int64 = 0
  private var lastAt: Double = 0
  private var progressAt: Double = 0
  private var playingSince: Double = 0
  private var playedBytes: Int64 = 0
  private var playedSeconds: Double = 0
  private var reported: Set<String> = []

  mutating func sample(bytes: Int64, frames: Int64, now: Double) -> [Event] {
    guard lastAt > 0 else {
      (lastBytes, lastFrames, lastAt) = (bytes, frames, now)
      return []
    }
    if frames > lastFrames {
      if playingSince == 0 { playingSince = now }
      progressAt = now
      playedBytes += max(0, bytes - lastBytes)
      playedSeconds += now - lastAt
    }
    (lastBytes, lastFrames, lastAt) = (bytes, frames, now)
    var events: [Event] = []
    if playingSince > 0, now - progressAt >= stallSeconds, reported.insert("stall").inserted {
      events.append(.stall)
    }
    if playedSeconds >= bitrateSeconds, !reported.contains("bitrate") {
      kbps = Int(Double(playedBytes) * 8 / 1000 / playedSeconds)
      reported.insert("bitrate")
      events.append(.bitrate)
    }
    if !reported.contains("stall"), playingSince > 0, now - playingSince >= smoothSeconds, progressAt == now,
       reported.insert("smooth").inserted {
      events.append(.smooth)
    }
    return events
  }
}

struct Doorbell: Codable {
  let camera: String
  let name: String
  let triggers: [String]
  var nativeRingEvents: [String]?
  var talkback = false
  var enabled = true
  /// Data channel label Home Assistant asks for in the WebRTC offer (Nest WebRTC cameras need one).
  var dataChannel: String?
  /// Entities shown as buttons on the call screen for this doorbell.
  var actions: [String]?
  /// Every live camera of the doorbell's device, including `camera`.
  var streams: [StreamCamera]?

  /// The cameras that can play this doorbell, or just its own when discovery found no others.
  var streamCameras: [StreamCamera] {
    if let streams, !streams.isEmpty { return streams }
    return [StreamCamera(camera: camera, rank: StreamChoice.medium, talkback: talkback, dataChannel: dataChannel)]
  }

  var flutterValue: JSON {
    ["cameraEntityId": camera, "name": name, "enabled": enabled, "actionEntityIds": actions ?? []]
  }

  func automationTrigger(for entity: String, id: String) -> JSON {
    if nativeRingEvents?.contains(entity) == true {
      return ["trigger": "event.received", "id": id,
              "target": ["entity_id": entity], "options": ["event_type": ["ring"]]]
    }
    var trigger: JSON = ["trigger": "state", "entity_id": entity, "id": id]
    if entity.hasPrefix("binary_sensor.") {
      trigger["to"] = "on"
    } else {
      trigger["not_from"] = ["unknown", "unavailable"]
      trigger["not_to"] = ["unknown", "unavailable"]
    }
    return trigger
  }
}

struct HACredentials: Codable {
  let url: URL
  let clientID: String
  let refreshToken: String
  var accessToken: String
  var expiration: Date
  var pendingRevocation: URL?
  /// The cleanup result saved with `pendingRevocation`, so a retried Disconnect still shows its warning.
  var pendingOutcome: RegistrationCleanup.Outcome?
}

/// How Disconnect takes this phone out of Home Assistant.
///
/// Standard users can't delete their Mobile App entry, and a session that Home Assistant has already
/// revoked can't delete anything. The registration webhook still accepts requests in both cases and keeps
/// delivering rings, so Disconnect clears its push target and doorbell subscriptions instead ("retiring"
/// it) and only reports success once Home Assistant confirms both changes.
/// The household's `script.doorbell_companion_call`, as installed from `assets/doorbell_call_script.json`.
enum CallScript {
  static let id = "doorbell_companion_call"
  /// Bumped with every change phones depend on. Matches the marker in the asset's description.
  static let version = 3
  /// Marks the script as installed by the app, with its version, as `doorbell_companion_script: 3` in its
  /// description. Any user can read it with `get_services`, so checking it runs nothing.
  static let marker = "doorbell_companion_script"

  enum Install: Equatable { case write, keepOurs, leaveAlone }

  /// What an administrator's phone does with the script already saved under the call script ID. A
  /// script without the marker belongs to someone else, and a newer one to a newer app: both stay untouched.
  static func install(existingMarker: Int?, exists: Bool) -> Install {
    guard exists else { return .write }
    guard let existingMarker else { return .leaveAlone }
    return existingMarker < version ? .write : .keepOurs
  }

  /// The version in a script's description, or nil when it has no marker.
  static func version(in description: String?) -> Int? {
    guard let description,
          let match = description.range(of: #"\b\#(marker):\s*[0-9]+"#, options: .regularExpression) else { return nil }
    return Int(description[match].drop { !$0.isNumber })
  }

  /// The marker version in the call script's description, from a `get_services` result.
  static func version(services: JSON?) -> Int? {
    version(in: ((services?["script"] as? JSON)?[id] as? JSON)?["description"] as? String)
  }

  /// Whether the script Home Assistant lists under the call script ID is one phones can call.
  static func compatible(version: Int?) -> Bool {
    guard let version else { return false }
    return version >= Self.version
  }

  /// Whether a call uses the script. A failed check throws, so the call retries it; only Home Assistant
  /// confirming a missing or incompatible script returns false.
  static func useScript(cached: Bool, isAdmin: Bool, check: () async throws -> Bool) async throws -> Bool {
    if cached { return true }
    if isAdmin { return false }
    return try await check()
  }

  /// Whether a script reply carries a call state for `ring`: the automation always sends the owner's call
  /// ID with the participant and left lists. Anything else is malformed.
  static func validState(ring: String, reply: JSON?) -> Bool {
    guard let reply, reply["ring_id"] as? String == ring,
          let owner = reply["call_id"] as? String, !owner.isEmpty,
          let participants = reply["participants"] as? [Any], participants.allSatisfy({ $0 is String }),
          let left = reply["left"] as? [Any], left.allSatisfy({ $0 is String }) else { return false }
    return true
  }
}

enum RegistrationCleanup {
  enum Plan: Equatable { case nothing, deleteEntry, retire }

  /// What the user is told after signing out. `retired` is nil when nothing was retired.
  enum Outcome: String, Codable, Equatable {
    case none, removable, stillRegistered

    init(retired: Bool?) {
      switch retired {
      case nil: self = .none
      case true?: self = .removable
      case false?: self = .stillRegistered
      }
    }
  }

  /// Picks the first cleanup step. `isAdmin` is the role saved at sign-in, or nil for sessions saved before
  /// the role was stored. A known standard user goes straight to retiring the registration: trying the
  /// admin-only DELETE first makes Home Assistant log a failed login.
  static func plan(isAdmin: Bool?, hasWebhook: Bool) -> Plan {
    if isAdmin != false { return .deleteEntry }
    return hasWebhook ? .retire : .nothing
  }

  /// True when Home Assistant accepted the emptied subscription sensor (`register_sensor` replies `success`).
  static func sensorCleared(_ reply: Data) -> Bool {
    (try? JSONSerialization.jsonObject(with: reply) as? [String: Any])?["success"] as? Bool == true
  }

  /// True when `update_registration` came back from this app's registration without push settings. Only the
  /// Home Assistant instance that holds the webhook replies with its registration, so this also confirms the
  /// request reached the right server.
  static func registrationRetired(_ reply: Data, appID: String) -> Bool {
    guard let registration = try? JSONSerialization.jsonObject(with: reply) as? [String: Any],
          registration["app_id"] as? String == appID,
          let appData = registration["app_data"] as? [String: Any] else { return false }
    return !appData.keys.contains { $0.hasPrefix("push_") }
  }

  /// Retires the registration on the first endpoint that confirms it. A connection error or an unconfirmed
  /// reply moves on to the next endpoint.
  static func retireOnAny(_ endpoints: [URL], retire: (URL) async throws -> Bool) async -> Bool {
    for endpoint in endpoints {
      if (try? await retire(endpoint)) == true { return true }
    }
    return false
  }
}

@MainActor
final class HomeAssistant {
  static let callback = "doorbell-companion://auth-callback"
  static let relayURL = URL(string: Bundle.main.object(forInfoDictionaryKey: "DoorbellCompanionRelayURL") as? String ?? "")!
  static var clientID: String { relayURL.appendingPathComponent("ios").absoluteString }

  private let defaults: UserDefaults
  private let session: URLSession
  private let loadStoredCredentials: () -> HACredentials?
  private let saveStoredCredentials: (HACredentials) throws -> Void
  private let deleteStoredCredentials: () throws -> Void
  private let webSockets = URLSession(configuration: .ephemeral)
  private var refreshTask: Task<String, Error>?
  private var credentials: HACredentials?
  private(set) var doorbells: [Doorbell]
  private(set) var availableActions: [HAAction]
  /// Entities shown on the call screen of every doorbell.
  private(set) var globalActions: [String]
  /// Icon keys the user picked per action entity; missing entries use the default for the entity type.
  private(set) var actionIcons: [String: String]
  private(set) var localURL: URL?
  private(set) var externalURL: URL?
  private var instanceID: String?
  private var instanceIDFetchedAt: TimeInterval = 0
  private let localVerifier = LocalHomeAssistant()
  private var deviceRegistration: String?
  /// Hex key of [deviceRegistration] once it supports encryption, kept in the Keychain.
  private var webhookSecret: String?
  private var registeredPushToken: String?
  private var registrationServer: URL?
  private let deviceID: String

  var url: URL? { credentials?.url }
  var pendingDisconnect: Bool { credentials?.pendingRevocation != nil }
  var endpoints: [URL] {
    var urls = [localURL, externalURL, url].compactMap { $0 }
    var seen = Set<String>()
    urls.removeAll { !seen.insert($0.absoluteString.lowercased()).inserted }
    return urls
  }
  var name: String { "Doorbell Companion iOS \(deviceID)" }
  /// The app ID this phone registers with; Home Assistant echoes it back for the registration.
  private var appID: String { Bundle.main.bundleIdentifier ?? "nl.niek.doorbellcompanion" }
  private var notifyService: String { "mobile_app_doorbell_companion_ios_\(deviceID)" }

  init(
    defaults: UserDefaults = .standard,
    session: URLSession? = nil,
    loadStoredCredentials: @escaping () -> HACredentials? = HomeAssistant.loadCredentials,
    saveStoredCredentials: @escaping (HACredentials) throws -> Void = HomeAssistant.saveCredentials,
    deleteStoredCredentials: @escaping () throws -> Void = HomeAssistant.deleteCredentials
  ) {
    self.defaults = defaults
    self.session = session ?? {
      let configuration = URLSessionConfiguration.ephemeral
      configuration.timeoutIntervalForRequest = 8
      configuration.timeoutIntervalForResource = 15
      return URLSession(configuration: configuration)
    }()
    self.loadStoredCredentials = loadStoredCredentials
    self.saveStoredCredentials = saveStoredCredentials
    self.deleteStoredCredentials = deleteStoredCredentials
    // Keychain items survive app uninstall on iOS, while UserDefaults is wiped.
    // Record device_id only after Keychain cleanup succeeds so a failed deletion retries on next launch.
    if let existingDeviceID = defaults.string(forKey: "device_id") {
      deviceID = existingDeviceID
      credentials = loadStoredCredentials()
    } else {
      credentials = nil
      deviceID = String(
        UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(12)
      ).lowercased()
      if (try? deleteStoredCredentials()) != nil {
        defaults.set(deviceID, forKey: "device_id")
      }
    }
    doorbells = defaults.data(forKey: "doorbells").flatMap {
      try? JSONDecoder().decode([Doorbell].self, from: $0)
    } ?? []
    availableActions = defaults.data(forKey: "available_actions").flatMap {
      try? JSONDecoder().decode([HAAction].self, from: $0)
    } ?? []
    globalActions = defaults.stringArray(forKey: "global_actions") ?? []
    actionIcons = defaults.dictionary(forKey: "action_icons") as? [String: String] ?? [:]
    localURL = defaults.url(forKey: "local_url")
    externalURL = defaults.url(forKey: "external_url")
    instanceID = defaults.string(forKey: "instance_id")
    deviceRegistration = defaults.string(forKey: "registration")
    webhookSecret = deviceRegistration == nil ? nil : Self.loadWebhookSecret()
    registeredPushToken = defaults.string(forKey: "registered_push_token")
    registrationServer = defaults.url(forKey: "registration_server")
    localVerifier.watch { [weak self] in self?.unverifiedLocalTargets() ?? [] }
  }

  nonisolated static func serverURL(_ raw: String) throws -> URL {
    let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    var components = URLComponents(string: value.contains("://") ? value : "https://\(value)")
    guard let scheme = components?.scheme?.lowercased(), ["http", "https"].contains(scheme),
          let host = components?.host, !host.isEmpty,
          components?.user == nil, components?.password == nil,
          components?.query == nil, components?.fragment == nil else {
      throw DoorbellCompanionError(localized("nativeInvalidUrl"))
    }
    while components?.path.hasSuffix("/") == true { components?.path.removeLast() }
    guard let url = components?.url else { throw DoorbellCompanionError(localized("nativeInvalidUrl")) }
    return url
  }

  func saveLocalURL(_ candidate: URL?) {
    guard let candidate, candidate.absoluteString.lowercased() != url?.absoluteString.lowercased() else { return }
    localURL = candidate
    defaults.set(candidate, forKey: "local_url")
    localVerifier.precheck()
  }

  func cachedICEServers() -> [JSON]? {
    guard let data = defaults.data(forKey: "ice_servers"),
          let servers = (try? JSONSerialization.jsonObject(with: data)) as? [JSON],
          !servers.isEmpty else { return nil }
    let raw = String(decoding: data, as: UTF8.self)
    let hasTurn = raw.contains("\"credential\"") || raw.contains("turn:") || raw.contains("turns:")
    if hasTurn {
      let savedAt = defaults.double(forKey: "ice_servers_time")
      if Date().timeIntervalSince1970 - savedAt >= 6 * 60 * 60 { return nil }
    }
    return servers
  }

  func saveTalkback(_ supported: Bool, camera: String) {
    var changed = false
    for index in doorbells.indices {
      if doorbells[index].camera == camera, doorbells[index].talkback != supported {
        doorbells[index].talkback = supported
        changed = true
      }
      for stream in doorbells[index].streams?.indices ?? 0..<0
      where doorbells[index].streams![stream].camera == camera && doorbells[index].streams![stream].talkback != supported {
        doorbells[index].streams![stream].talkback = supported
        changed = true
      }
    }
    if changed { saveDoorbells() }
  }

  /// The camera to stream for `bell` on the current network, with its talkback and data channel.
  func stream(for bell: Doorbell) -> StreamCamera {
    let current = selectedDoorbell(camera: bell.camera) ?? bell
    let streams = current.streamCameras
    let quality = UserDefaults.standard.string(forKey: "videoQuality") ?? "auto"
    let sharpest = streams.max { $0.rank < $1.rank }?.camera
    let sharp = NetworkCost.shared.key.flatMap {
      StreamSpeed.wantsSharp(StreamSpeed.history($0), sharpKbps: sharpest.flatMap(StreamSpeed.bitrate),
                             now: Date().timeIntervalSince1970)
    }
    // Without a measurement yet, Wi-Fi tries the sharp stream and mobile data the light one.
    let metered = NetworkCost.shared.metered
    let light = sharp.map { !$0 } ?? metered
    let chosen = StreamChoice.pick(streams, fallback: current.camera, metered: light, quality: quality)
    if streams.count > 1 {
      NSLog("Doorbell Companion: streaming %@ for %@ (measured=%@, metered=%@, quality=%@)", chosen, current.camera,
            sharp.map { $0 ? "sharp" : "light" } ?? "none", metered.map { String($0) } ?? "unknown", quality)
    }
    return streams.first { $0.camera == chosen }
      ?? StreamCamera(camera: current.camera, rank: StreamChoice.medium, talkback: current.talkback,
                      dataChannel: current.dataChannel)
  }

  /// Whether `camera` is the sharpest of `bell`'s streams, when it has a lighter one.
  func isSharpestStream(_ camera: String, of bell: Doorbell) -> Bool {
    let streams = (selectedDoorbell(camera: bell.camera) ?? bell).streamCameras
    guard let top = streams.map(\.rank).max(), streams.contains(where: { $0.rank < top }) else { return false }
    return streams.contains { $0.camera == camera && $0.rank == top }
  }

  /// Whether any doorbell has more than one stream to choose from.
  var hasStreamChoice: Bool { doorbells.contains { $0.streamCameras.count > 1 } }

  /// Remembers a camera's data channel from a call's client config so the next prebuilt offer includes it.
  func saveDataChannel(_ label: String?, camera: String) {
    var changed = false
    for index in doorbells.indices {
      if doorbells[index].camera == camera, doorbells[index].dataChannel != label {
        doorbells[index].dataChannel = label
        changed = true
      }
      for stream in doorbells[index].streams?.indices ?? 0..<0
      where doorbells[index].streams![stream].camera == camera && doorbells[index].streams![stream].dataChannel != label {
        doorbells[index].streams![stream].dataChannel = label
        changed = true
      }
    }
    if changed { saveDoorbells() }
  }

  func saveICEServers(_ servers: [JSON]) {
    guard !servers.isEmpty,
          let data = try? JSONSerialization.data(withJSONObject: servers) else { return }
    defaults.set(data, forKey: "ice_servers")
    defaults.set(Date().timeIntervalSince1970, forKey: "ice_servers_time")
  }

  func signIn(at url: URL, with code: String, verifier: String) async throws {
    let response = try await tokenResponse(url: url, fields: [
      "grant_type": "authorization_code", "code": code, "client_id": Self.clientID,
      "code_verifier": verifier,
    ])
    guard let access = response["access_token"] as? String,
          let refresh = response["refresh_token"] as? String else {
      throw DoorbellCompanionError(localized("nativeSignInFailed"))
    }
    let value = HACredentials(
      url: url, clientID: Self.clientID, refreshToken: refresh, accessToken: access,
      expiration: Date().addingTimeInterval(response["expires_in"] as? Double ?? 1800)
    )
    try saveStoredCredentials(value)
    defaults.set(deviceID, forKey: "device_id")
    if credentials?.url != url {
      localURL = nil
      externalURL = nil
      instanceID = nil
      localVerifier.clear()
      defaults.removeObject(forKey: "local_url")
      defaults.removeObject(forKey: "external_url")
      defaults.removeObject(forKey: "instance_id")
      defaults.removeObject(forKey: "ice_servers")
      defaults.removeObject(forKey: "ice_servers_time")
    }
    credentials = value
    if registrationServer != url {
      deviceRegistration = nil
      webhookSecret = nil
      try? Self.deleteWebhookSecret()
      registeredPushToken = nil
      defaults.removeObject(forKey: "registration")
      defaults.removeObject(forKey: "registered_push_token")
      defaults.removeObject(forKey: "synced_doorbell_subscription")
    }
  }

  func accessToken(forceRefresh: Bool = false) async throws -> String {
    if let refreshTask { return try await refreshTask.value }
    guard let credentials else { throw DoorbellCompanionError(localized("nativeSignInFirst")) }
    if !forceRefresh && credentials.expiration.timeIntervalSinceNow > 120 {
      return credentials.accessToken
    }
    let candidates = endpoints
    let fields = [
      "grant_type": "refresh_token", "refresh_token": credentials.refreshToken,
      "client_id": credentials.clientID,
    ]
    let task = Task {
      let refreshed = try await withThrowingTaskGroup(of: Result<HACredentials, Error>.self) { group in
        for endpoint in candidates {
          group.addTask { @MainActor in
            do {
              let response = try await self.tokenResponse(url: endpoint, fields: fields)
              guard let access = response["access_token"] as? String, !access.isEmpty else {
                throw DoorbellCompanionError(localized("nativeSignInFailed"))
              }
              var updated = credentials
              updated.accessToken = access
              updated.expiration = Date().addingTimeInterval(response["expires_in"] as? Double ?? 1800)
              return .success(updated)
            } catch {
              return .failure(error)
            }
          }
        }
        var rejected = false
        var onlyTransportFailures = !candidates.isEmpty
        for try await result in group {
          switch result {
          case .success(let updated):
            group.cancelAll()
            return updated
          case .failure(let error):
            if error is HARefreshRejectedError { rejected = true }
            if !isHomeAssistantTransportError(error) { onlyTransportFailures = false }
          }
        }
        try Task.checkCancellation()
        if rejected { throw HARefreshRejectedError() }
        throw HARefreshFailedError(retryable: onlyTransportFailures)
      }
      try Task.checkCancellation()
      guard self.credentials?.refreshToken == credentials.refreshToken else { throw CancellationError() }
      try saveStoredCredentials(refreshed)
      self.credentials = refreshed
      return refreshed.accessToken
    }
    refreshTask = task
    defer { refreshTask = nil }
    return try await task.value
  }

  func authorizedSocket(at endpoint: URL, token: String, session: URLSession? = nil) async throws -> HASocket {
    try await authorizedSocket(at: endpoint, session: session) { token }
  }

  func authorizedSocket(at endpoint: URL, session: URLSession? = nil, token: () async throws -> String) async throws -> HASocket {
    guard await verifyLocalEndpoint(endpoint) else { throw URLError(.cannotConnectToHost) }
    let socket = HASocket(baseURL: endpoint, session: session ?? webSockets)
    do {
      guard try await socket.receive()["type"] as? String == "auth_required" else {
        throw DoorbellCompanionError(localized("nativeConnectionFailed"))
      }
      let access = try await token()
      try Task.checkCancellation()
      try await socket.send(["type": "auth", "access_token": access])
      let responseType = try await socket.receive()["type"] as? String
      if responseType == "auth_invalid" {
        throw HAAuthRejectedError()
      }
      guard responseType == "auth_ok" else {
        throw DoorbellCompanionError(localized("nativeConnectionFailed"))
      }
      return socket
    } catch {
      socket.close()
      throw error
    }
  }

  /// Races all known endpoints in parallel and retries once with a force-refreshed token if HA rejects auth.
  func firstAuthorizedSocket(endpoints: [URL], tokenTask: Task<String, Error>? = nil) async throws -> HASocket {
    do {
      let resolvedTokenTask = tokenTask ?? Task { [self] in try await self.accessToken() }
      return try await raceAuthorizedSockets(endpoints: endpoints, tokenTask: resolvedTokenTask)
    } catch is HAAuthRejectedError {
      let refreshed = try await accessToken(forceRefresh: true)
      let retryTask = Task<String, Error> { refreshed }
      return try await raceAuthorizedSockets(endpoints: endpoints, tokenTask: retryTask)
    }
  }

  private func raceAuthorizedSockets(endpoints: [URL], tokenTask: Task<String, Error>) async throws -> HASocket {
    enum Attempt {
      case connected(HASocket)
      case authRejected
      case refreshRejected
      case refreshFailed(HARefreshFailedError)
      case failed
      case timeout
    }
    let outcome: Attempt = await withTaskGroup(of: Attempt.self) { group in
      for endpoint in endpoints {
        group.addTask { @MainActor [self] in
          do {
            let socket = try await self.authorizedSocket(at: endpoint) { try await tokenTask.value }
            if Task.isCancelled {
              socket.close()
              return .failed
            }
            return .connected(socket)
          } catch is HAAuthRejectedError {
            return .authRejected
          } catch is HARefreshRejectedError {
            return .refreshRejected
          } catch let error as HARefreshFailedError {
            return .refreshFailed(error)
          } catch {
            return .failed
          }
        }
      }
      group.addTask {
        // The socket exchange gets its own deadline after the shared refresh finishes.
        do {
          _ = try await tokenTask.value
        } catch is HARefreshRejectedError {
          return .refreshRejected
        } catch let error as HARefreshFailedError {
          return .refreshFailed(error)
        } catch {
          return .timeout
        }
        try? await Task.sleep(nanoseconds: 8_000_000_000)
        return .timeout
      }
      var pending = endpoints.count
      var failure = Attempt.failed
      while let result = await group.next() {
        switch result {
        case .connected(let socket):
          group.cancelAll()
          for await other in group {
            if case .connected(let loser) = other { loser.close() }
          }
          return .connected(socket)
        case .authRejected:
          failure = .authRejected
          pending -= 1
          if pending > 0 { continue }
        case .refreshRejected, .refreshFailed:
          // Every endpoint awaits the same token task.
          failure = result
        case .failed:
          pending -= 1
          if pending > 0 { continue }
        case .timeout:
          break
        }
        group.cancelAll()
        for await other in group {
          switch other {
          case .connected(let loser): loser.close()
          case .refreshRejected, .refreshFailed: failure = other
          case .authRejected:
            if case .failed = failure { failure = other }
          case .failed, .timeout: break
          }
        }
        return failure
      }
      return failure
    }
    if Task.isCancelled {
      if case .connected(let socket) = outcome { socket.close() }
      throw CancellationError()
    }
    switch outcome {
    case .connected(let socket):
      return socket
    case .authRejected:
      throw HAAuthRejectedError()
    case .refreshRejected:
      throw HARefreshRejectedError()
    case .refreshFailed(let error):
      throw error
    case .failed, .timeout:
      throw HAWebSocketUnavailableError()
    }
  }

  func refreshDoorbells() async throws {
    let socket = try await firstAuthorizedSocket(endpoints: endpoints)
    defer { socket.close() }

    // Phase 1: fetch registries, states, and config in a single pipelined RTT.
    let phase1 = try await socket.pipeline([
      (type: "config/device_registry/list", fields: [:], required: true),
      (type: "config/entity_registry/list", fields: [:], required: true),
      (type: "get_states", fields: [:], required: true),
      (type: "get_config", fields: [:], required: true),
      (type: "auth/current_user", fields: [:], required: false),
      // The call script's version is in its service description. Reading it runs nothing, and unlike
      // the entity ID it can't be renamed away from the service phones call.
      (type: "get_services", fields: [:], required: false),
    ])
    let devices = phase1[0] as? [JSON] ?? []
    let entities = phase1[1] as? [JSON] ?? []
    let states = phase1[2] as? [JSON] ?? []
    let config = phase1[3] as? JSON ?? [:]
    let user = phase1[4] as? JSON
    let isAdmin = user?["is_admin"] as? Bool == true
    let callScript = CallScript.compatible(version: CallScript.version(services: phase1[5] as? JSON))

    let disabled = Set(doorbells.filter { !$0.enabled }.map(\.camera))
    var discovered = Self.discoverDoorbells(devices: devices, entities: entities, states: states,
                                            version: config["version"] as? String)

    // Phase 2: disable preload_stream (faster IDR keyframe on Protect), warm ICE config, and read capabilities.
    if !discovered.isEmpty {
      var phase2Requests: [(type: String, fields: JSON, required: Bool)] = []
      // Every stream a call may open, so the choice can prefer one with two-way audio.
      var cameras: [String] = []
      for bell in discovered {
        for stream in bell.streamCameras where !cameras.contains(stream.camera) { cameras.append(stream.camera) }
      }
      // camera/update_prefs needs an administrator; other users keep the household's setting. Every
      // stream a call may open keeps preload off, so Protect sends a keyframe at once and battery
      // doorbells can sleep.
      for camera in cameras where isAdmin {
        phase2Requests.append((
          type: "camera/update_prefs",
          fields: ["entity_id": camera, "preload_stream": false],
          required: false
        ))
      }
      let capStartIndex = phase2Requests.count
      for camera in cameras {
        phase2Requests.append((
          type: "camera/capabilities",
          fields: ["entity_id": camera],
          required: false
        ))
      }
      let configStartIndex = phase2Requests.count
      for camera in cameras {
        phase2Requests.append((
          type: "camera/webrtc/get_client_config",
          fields: ["entity_id": camera],
          required: false
        ))
      }

      let phase2 = try await socket.pipeline(phase2Requests)
      var savedICE = false
      var talkback: [String: Bool] = [:]
      var dataChannels: [String: String] = [:]
      for (offset, camera) in cameras.enumerated() {
        let cap = phase2[capStartIndex + offset] as? JSON
        talkback[camera] = cap?["two_way_audio"] as? Bool
        let clientConfig = phase2[configStartIndex + offset] as? JSON
        if !savedICE,
           let servers = (clientConfig?["configuration"] as? JSON)?["iceServers"] as? [JSON] {
          saveICEServers(servers)
          savedICE = true
        }
        dataChannels[camera] = clientConfig?["dataChannel"] as? String
      }
      for index in discovered.indices {
        let previous = selectedDoorbell(camera: discovered[index].camera)
        let own = discovered[index].camera
        discovered[index].talkback = talkback[own] ?? previous?.talkback ?? false
        discovered[index].dataChannel = dataChannels[own]
        discovered[index].enabled = !disabled.contains(own)
        for stream in discovered[index].streams?.indices ?? 0..<0 {
          let camera = discovered[index].streams![stream].camera
          discovered[index].streams![stream].talkback = talkback[camera]
            ?? previous?.streams?.first { $0.camera == camera }?.talkback ?? false
          discovered[index].streams![stream].dataChannel = dataChannels[camera]
        }
      }
    }

    // Read the selections now, not before the awaits above: an edit saved while the refresh was
    // running must not be undone by it.
    let chosenActions = Dictionary(doorbells.compactMap { bell in bell.actions.map { (bell.camera, $0) } },
                                   uniquingKeysWith: { first, _ in first })
    for index in discovered.indices {
      discovered[index].actions = chosenActions[discovered[index].camera]
    }
    doorbells = discovered
    defaults.set(isAdmin, forKey: "is_admin")
    defaults.set(callScript, forKey: "call_script")
    // Push setup can run before discovery, and older versions never saved the user ID.
    var newUser = false
    if let userID = user?["id"] as? String, !userID.isEmpty, userID != defaults.string(forKey: "user_id") {
      defaults.set(userID, forKey: "user_id")
      newUser = true
    }
    availableActions = HAAction.discover(states: states)
    defaults.set(try? JSONEncoder().encode(availableActions), forKey: "available_actions")
    saveDoorbells()
    if let advertisedInternal = (config["internal_url"] as? String).flatMap({ try? Self.serverURL($0) }) {
      let existingIsIP = localURL?.host.map { !$0.lowercased().hasSuffix(".local") } == true
      let advertisedIsLocal = advertisedInternal.host?.lowercased().hasSuffix(".local") == true
      if !(existingIsIP && advertisedIsLocal) {
        localURL = advertisedInternal
      }
    }
    externalURL = (config["external_url"] as? String).flatMap { try? Self.serverURL($0) }
    defaults.set(localURL, forKey: "local_url")
    defaults.set(externalURL, forKey: "external_url")
    localVerifier.precheck()
    // The shared automation only accepts calls from subscribed users, so send the ID right away. The
    // app queues this behind any push setup already running, which may have started without the ID.
    if newUser { userChanged?() }
  }

  static func discoverDoorbells(devices: [JSON], entities: [JSON], states: [JSON],
                                version: String? = nil) -> [Doorbell] {
    var names: [String: String] = [:]
    for device in devices {
      guard let id = device["id"] as? String else { continue }
      names[id] = device["name_by_user"] as? String ?? device["name"] as? String
    }
    var friendlyNames: [String: String] = [:]
    var doorbellStates = Set<String>()
    var ringEvents = Set<String>()
    for state in states {
      guard let id = state["entity_id"] as? String else { continue }
      let attributes = state["attributes"] as? JSON
      friendlyNames[id] = attributes?["friendly_name"] as? String
      if attributes?["device_class"] as? String == "doorbell" {
        doorbellStates.insert(id)
      }
      if (attributes?["event_types"] as? [String])?.contains("ring") == true {
        ringEvents.insert(id)
      }
    }
    // The event.received trigger became available without opting in to Labs in 2026.7.
    let versionParts = version?.split(separator: ".") ?? []
    let supportsEventTrigger = versionParts.count >= 2 &&
      (Int(versionParts[0]) ?? 0, Int(versionParts[1]) ?? 0) >= (2026, 7)
    var cameras: [String: [JSON]] = [:]
    var standalone: [JSON] = []
    var rings: [String: [String]] = [:]
    for entity in entities {
      guard entity["disabled_by"] == nil || entity["disabled_by"] is NSNull,
            let id = entity["entity_id"] as? String else { continue }
      let device = entity["device_id"] as? String
      if id.hasPrefix("camera.") {
        if let device { cameras[device, default: []].append(entity) }
        else { standalone.append(entity) }
      } else if let device, id.hasPrefix("binary_sensor.") || id.hasPrefix("event.") {
        let classes = ["translation_key", "original_device_class", "device_class"]
        // Reolink only creates its Visitor sensor for doorbell channels, and it has no device class.
        let reolinkVisitor = id.hasPrefix("binary_sensor.") && entity["platform"] as? String == "reolink"
          && entity["translation_key"] as? String == "visitor"
        if doorbellStates.contains(id) || reolinkVisitor
            || classes.contains(where: { entity[$0] as? String == "doorbell" })
            || id.hasSuffix("_doorbell") {
          rings[device, default: []].append(id)
          if id.hasPrefix("event."), entity["platform"] as? String == "unifiprotect" {
            ringEvents.insert(id)
          }
        }
      }
    }
    var result: [Doorbell] = []
    for (device, triggers) in rings {
      guard let best = cameras[device]?.min(by: { cameraRank($0) < cameraRank($1) }),
            let camera = best["entity_id"] as? String else { continue }
      let events = triggers.filter { $0.hasPrefix("event.") }
      let selected = events.isEmpty ? triggers : events
      let native = supportsEventTrigger ? events.filter { ringEvents.contains($0) } : []
      var bell = Doorbell(camera: camera, name: names[device] ?? friendlyNames[camera] ?? camera,
                          triggers: selected, nativeRingEvents: native.isEmpty ? nil : native)
      bell.streams = StreamChoice.streams(cameras[device] ?? [], camera: camera)
      result.append(bell)
    }
    if result.isEmpty {
      result = (cameras.values.flatMap { $0 } + standalone).compactMap { entity in
        guard let camera = entity["entity_id"] as? String else { return nil }
        let device = entity["device_id"] as? String
        let name = device.flatMap { names[$0] } ?? friendlyNames[camera] ?? camera
        return Doorbell(camera: camera, name: name, triggers: [])
      }
    }
    return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
  }

  private static func cameraRank(_ entity: JSON) -> Int {
    let id = entity["entity_id"] as? String ?? ""
    let unique = entity["unique_id"] as? String ?? ""
    if unique.hasSuffix("_1") || id.contains("medium") { return 0 }
    if unique.hasSuffix("_0") { return 1 }
    if id.contains("package") || unique.hasSuffix("_3") { return 3 }
    return 2
  }

  func selectedDoorbell(camera: String? = nil) -> Doorbell? {
    if let camera, !camera.isEmpty { return doorbells.first { $0.camera == camera } }
    return doorbells.first { $0.enabled }
  }

  func setEnabled(_ camera: String, _ enabled: Bool) {
    if let index = doorbells.firstIndex(where: { $0.camera == camera }) {
      doorbells[index].enabled = enabled
      saveDoorbells()
    }
  }

  /// Sets the call-screen actions for one doorbell, or for all doorbells when `camera` is nil.
  func setActions(camera: String?, _ ids: [String]) {
    guard let camera, !camera.isEmpty else {
      globalActions = ids
      defaults.set(ids, forKey: "global_actions")
      return
    }
    if let index = doorbells.firstIndex(where: { $0.camera == camera }) {
      doorbells[index].actions = ids.isEmpty ? nil : ids
      saveDoorbells()
    }
  }

  func setActionIcon(_ entity: String, _ icon: String?) {
    if let icon, !icon.isEmpty { actionIcons[entity] = icon } else { actionIcons[entity] = nil }
    defaults.set(actionIcons, forKey: "action_icons")
  }

  /// Actions for a call: the ones for every doorbell first, then this doorbell's own.
  func actions(for camera: String) -> [HAAction] {
    let own = doorbells.first { $0.camera == camera }?.actions ?? []
    var seen = Set<String>()
    return (globalActions + own).filter { seen.insert($0).inserted }.compactMap { id in
      availableActions.first { $0.entityId == id }
    }
  }

  func runAction(_ action: HAAction, for bell: Doorbell) async throws {
    let token = try await accessToken()
    let candidates = endpoints
    let endpoint = candidates.count == 1 ? candidates[0] : try await reachableEndpoint(token: token)
    let service = action.service
    _ = try await request(at: endpoint, path: "api/services/\(service.domain)/\(service.name)",
                          token: token, json: action.serviceData(for: bell))
  }

  func setupPush(token pushToken: String, force: Bool = false) async throws {
    guard url != nil else { return }
    let syncKey = "synced_doorbell_subscription"
    let enabled = doorbells.filter { $0.enabled && !$0.triggers.isEmpty }
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    // v3 adds the call script and the user ID. Bumping it makes existing admins run setup once.
    let userID = defaults.string(forKey: "user_id") ?? ""
    let subscriptionState = try Data("shared-calls-v3:\(userID):".utf8) + encoder.encode(enabled)
    if !force, deviceRegistration != nil, webhookSecret != nil, registeredPushToken == pushToken, instanceID != nil,
       defaults.data(forKey: syncKey) == subscriptionState {
      return
    }
    let token = try await accessToken()
    let endpoint = try await reachableEndpoint(token: token)
    let pushURL = Self.relayURL.appendingPathComponent("push/ios").absoluteString
    let deviceInfo = registrationInfo(appData: ["push_url": pushURL, "push_token": pushToken])
    // Registrations from older versions accept plain requests from anyone who has seen their
    // webhook ID, which the relay does. Turn encryption on first; if that is no longer possible,
    // register this phone again.
    if let registration = deviceRegistration, webhookSecret == nil,
       try await !enableWebhookEncryption(at: endpoint, registration: registration) {
      deviceRegistration = nil
    }
    if let registration = deviceRegistration, registeredPushToken != pushToken || force {
      do {
        _ = try await webhook(at: endpoint, registration: registration, type: "update_registration", data: deviceInfo)
      } catch let error as HAHTTPError where error.status == 404 || error.status == 410 {
        deviceRegistration = nil
      }
    }
    if deviceRegistration == nil {
      let response = try await request(at: endpoint, path: "api/mobile_app/registrations",
                                       token: token, json: deviceInfo.merging([
        "device_id": deviceID, "app_id": appID, "app_name": "Doorbell Companion",
        "os_name": "iOS", "supports_encryption": true,
      ]) { _, new in new })
      guard let object = try JSONSerialization.jsonObject(with: response) as? JSON,
            let webhook = object["webhook_id"] as? String else {
        throw DoorbellCompanionError(localized("nativeRegistrationFailed"))
      }
      guard let secret = object["secret"] as? String, Self.webhookKey(secret) != nil else {
        throw DoorbellCompanionError("Home Assistant did not enable encryption for this iPhone")
      }
      try Self.saveWebhookSecret(secret)
      webhookSecret = secret
      deviceRegistration = webhook
      registrationServer = url
      defaults.set(webhook, forKey: "registration")
      defaults.set(url, forKey: "registration_server")
    }
    registeredPushToken = pushToken
    defaults.set(pushToken, forKey: "registered_push_token")
    if force || instanceID == nil, let registration = deviceRegistration {
      await saveInstanceID(at: endpoint, registration: registration)
    }

    // The shared automation is household setup and needs an administrator. Everyone else only
    // registers this phone, so an admin's first sign-in sets up calls for the whole household.
    // Installs from before this check have no stored role: they keep the old behaviour.
    let householdReady: Bool
    if defaults.object(forKey: "is_admin") as? Bool ?? true {
      try await syncSharedAutomation(at: endpoint, token: token, refreshTriggers: force)
      try await syncCallScript(at: endpoint, token: token)
      householdReady = true
    } else {
      // Standard users call the script, so it must carry the compatible marker too.
      if try await sharedAutomationEnabled(at: endpoint, token: token) {
        householdReady = try await checkCallScript(at: endpoint, token: token)
      } else {
        householdReady = false
      }
    }
    guard let registration = deviceRegistration else { throw DoorbellCompanionError(localized("nativeRegistrationFailed")) }
    var routes: [String: [String: String]] = [:]
    for bell in enabled {
      for entity in bell.triggers {
        routes[entity] = ["camera_entity_id": bell.camera, "doorbell_name": bell.name]
      }
    }
    // The shared automation only accepts call requests from the users of subscribed phones.
    var subscription: JSON = ["service": "notify.\(notifyService)", "doorbells": routes]
    if !userID.isEmpty { subscription["user_id"] = userID }
    let result = try await webhook(at: endpoint, registration: registration, type: "register_sensor", data: [
      "type": "sensor", "unique_id": "doorbell_companion_subscription", "name": "Doorbell subscription",
      "entity_category": "diagnostic", "state": routes.count,
      "attributes": ["doorbell_companion_subscription": subscription],
    ])
    guard (try JSONSerialization.jsonObject(with: result) as? JSON)?["success"] as? Bool == true else {
      throw DoorbellCompanionError(localized("nativeSaveSubscriptionsFailed"))
    }
    // The phone is registered either way, so calls start as soon as an administrator signs in.
    guard householdReady else {
      defaults.removeObject(forKey: syncKey)
      throw DoorbellCompanionError(Self.needsHouseholdSetup)
    }
    // Without the user ID, sync again next time. Discovery runs it as soon as it learns the ID.
    if userID.isEmpty {
      defaults.removeObject(forKey: syncKey)
    } else {
      defaults.set(subscriptionState, forKey: syncKey)
    }
  }

  static let needsHouseholdSetup = localized("nativeNeedsHouseholdSetup")

  private func registrationInfo(appData: JSON) -> JSON {
    [
      "device_name": name, "manufacturer": "Apple", "model": "iOS",
      "app_version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "1.0",
      "os_version": ProcessInfo.processInfo.operatingSystemVersionString, "app_data": appData,
    ]
  }

  /// Whether an administrator has installed the shared automation and it is on. Automation
  /// entities expose their config ID as the `id` attribute, which any user can read.
  private func sharedAutomationEnabled(at endpoint: URL, token: String) async throws -> Bool {
    guard let id = try Self.sharedAutomationTemplate()["id"] as? String else {
      throw DoorbellCompanionError(localized("nativeSetupFailed"))
    }
    let data = try await request(at: endpoint, path: "api/states", token: token)
    let states = try JSONSerialization.jsonObject(with: data) as? [JSON] ?? []
    return states.contains { state in
      (state["entity_id"] as? String)?.hasPrefix("automation.") == true &&
        (state["attributes"] as? JSON)?["id"] as? String == id &&
        state["state"] as? String == "on"
    }
  }

  static func sharedAutomationTemplate() throws -> JSON {
    guard let assetURL = Bundle.main.privateFrameworksURL?
      .appendingPathComponent("App.framework/flutter_assets/assets/doorbell_automation.json"),
          let config = try JSONSerialization.jsonObject(with: Data(contentsOf: assetURL)) as? JSON else {
      throw DoorbellCompanionError(localized("nativeSetupFailed"))
    }
    return config
  }

  private func syncSharedAutomation(at endpoint: URL, token: String, refreshTriggers: Bool) async throws {
    var config = try Self.sharedAutomationTemplate()
    guard let id = config["id"] as? String, let dispatchTriggers = config["triggers"] as? [JSON] else {
      throw DoorbellCompanionError(localized("nativeSetupFailed"))
    }
    let path = "api/config/automation/config/\(id)"
    let data = try await request(at: endpoint, path: path, token: token, allowMissing: true)
    let existing = (try? JSONSerialization.jsonObject(with: data)) as? JSON ?? [:]
    // Upgrade the actions without replacing the household's triggers with a cached device list.
    if !refreshTriggers, let triggers = existing["triggers"] as? [JSON] {
      guard !(existing["actions"] as? NSArray ?? []).isEqual(config["actions"]) else { return }
      config["triggers"] = triggers
      _ = try await request(at: endpoint, path: path, token: token, json: config)
      return
    }
    var ringTriggers: [String: JSON] = [:]
    for bell in doorbells {
      for entity in bell.triggers {
        ringTriggers[entity] = bell.automationTrigger(for: entity, id: entity)
      }
    }
    if ringTriggers.isEmpty, existing["triggers"] != nil { return }
    config["triggers"] = dispatchTriggers + ringTriggers.keys.sorted().compactMap { ringTriggers[$0] }
    let current = existing as NSDictionary
    if config.allSatisfy({ key, value in
      key == "id" || (value as? NSObject)?.isEqual(current[key]) == true
    }) { return }
    _ = try await request(at: endpoint, path: path, token: token, json: config)
  }

  static let callScriptID = CallScript.id
  /// Called when discovery saves a new Home Assistant user ID, so push setup runs again with it.
  var userChanged: (() -> Void)?
  /// Whether Home Assistant has the call signalling script, refreshed on discovery.
  var hasCallScript: Bool { defaults.bool(forKey: "call_script") }
  /// Installs from before the role was stored were signed in as administrators.
  var isAdmin: Bool { defaults.object(forKey: "is_admin") as? Bool ?? true }

  /// Installs or updates the script that lets any signed-in user check, answer, join, leave and
  /// decline calls (the general event APIs need an administrator). Older phones keep firing the
  /// automation's events directly, so both can share a call.
  private func syncCallScript(at endpoint: URL, token: String) async throws {
    guard let assetURL = Bundle.main.privateFrameworksURL?
      .appendingPathComponent("App.framework/flutter_assets/assets/doorbell_call_script.json"),
          var config = try JSONSerialization.jsonObject(with: Data(contentsOf: assetURL)) as? JSON else {
      throw DoorbellCompanionError(localized("nativeSetupFailed"))
    }
    config.removeValue(forKey: "id")
    let path = "api/config/script/config/\(Self.callScriptID)"
    let data = try await request(at: endpoint, path: path, token: token, allowMissing: true)
    // A missing script comes back as an error message, not as a config with a sequence.
    let existing = ((try? JSONSerialization.jsonObject(with: data)) as? JSON).flatMap { $0["sequence"] == nil ? nil : $0 }
    // Test builds of version 2 kept the marker in the script variables.
    let marker = CallScript.version(in: existing?["description"] as? String)
      ?? (existing?["variables"] as? JSON)?[CallScript.marker] as? Int
    switch CallScript.install(existingMarker: marker, exists: existing != nil) {
    case .leaveAlone:
      // Someone else's script uses this ID: don't overwrite it. Calls fall back to events for admins.
      NSLog("Doorbell Companion is leaving an unrelated script.\(Self.callScriptID) untouched")
      defaults.set(false, forKey: "call_script")
      return
    case .keepOurs: break
    case .write: _ = try await request(at: endpoint, path: path, token: token, json: config)
    }
    defaults.set(true, forKey: "call_script")
  }

  /// Reads the call script's marker from its service description, which any user can do without running
  /// the script, and saves whether it is compatible.
  @discardableResult
  func checkCallScript(at endpoint: URL? = nil, token: String? = nil) async throws -> Bool {
    let token = if let token { token } else { try await accessToken() }
    let endpoint = if let endpoint { endpoint } else { try await reachableEndpoint(token: token) }
    let data = try await request(at: endpoint, path: "api/services", token: token)
    let domains = try JSONSerialization.jsonObject(with: data) as? [JSON] ?? []
    let script = domains.first { $0["domain"] as? String == "script" }?["services"] as? JSON
    let ready = CallScript.compatible(version: CallScript.version(services: script.map { ["script": $0] }))
    defaults.set(ready, forKey: "call_script")
    return ready
  }

  func forgetCallScript() { defaults.set(false, forKey: "call_script") }

  /// Runs one call signalling request without waiting for the call's state (used to decline).
  func callScript(_ data: JSON) async throws {
    guard !pendingDisconnect else { return }
    let token = try await accessToken()
    let endpoint = try await reachableEndpoint(token: token)
    _ = try await request(at: endpoint, path: "api/services/script/\(Self.callScriptID)",
                          token: token, json: data)
  }

  func postCallEvent(_ data: JSON) async throws {
    guard !pendingDisconnect else { return }
    let token = try await accessToken()
    let endpoint = try await reachableEndpoint(token: token)
    _ = try await request(at: endpoint, path: "api/events/doorbell_companion_call",
                          token: token, json: data)
  }

  func testPush(bell: Doorbell) async throws {
    let token = try await accessToken()
    let endpoint = try await reachableEndpoint(token: token)
    var payload = pushPayload(for: bell)
    var data = payload["data"] as? JSON ?? [:]
    data["event_ms"] = String(Int(Date().timeIntervalSince1970 * 1000))
    payload["data"] = data
    _ = try await request(at: endpoint, path: "api/services/notify/\(notifyService)",
                          token: token, json: payload)
  }

  private func pushPayload(for bell: Doorbell) -> JSON {
    ["title": bell.name, "message": "Someone is at the door", "data": [
      "type": "doorbell_ring", "camera_entity_id": bell.camera, "doorbell_name": bell.name,
    ]]
  }

  /// Signs out of Home Assistant. Returns a notice when this phone's Mobile App entry is still
  /// listed because only an administrator can delete it, and says whether it still gets rings.
  @discardableResult
  func disconnect(forceLocal: Bool = false) async throws -> String? {
    guard let credentials else { return nil }
    var outcome = RegistrationCleanup.Outcome.none
    if !forceLocal {
      let endpoint: URL
      if let pending = credentials.pendingRevocation {
        endpoint = pending
        // The retry skips the cleanup, so show the warning the first attempt saved.
        outcome = credentials.pendingOutcome ?? .none
      } else {
        let token: String
        do {
          token = try await accessToken(forceRefresh: true)
        } catch is HARefreshRejectedError {
          // Home Assistant already rejected this refresh token (for example, after a backup restore or
          // when the user was deactivated). The registration webhook keeps delivering rings, so retire it
          // while this phone still knows it. perform(_:at:) only sends to verified local endpoints.
          var retired: Bool?
          if let registration = deviceRegistration {
            retired = await RegistrationCleanup.retireOnAny(endpoints) {
              try await self.retireRegistration(at: $0, registration: registration)
            }
          }
          let notice = notice(for: RegistrationCleanup.Outcome(retired: retired))
          try clearLocalSession()
          return notice
        }
        endpoint = try await reachableEndpoint(token: token)
        let retire: Bool
        switch RegistrationCleanup.plan(isAdmin: defaults.object(forKey: "is_admin") as? Bool,
                                        hasWebhook: deviceRegistration != nil) {
        case .nothing:
          retire = false
        case .retire:
          retire = true
        case .deleteEntry:
          // A role saved before the user lost admin rights gets 401/403 here; retire instead.
          if let entryID = try await registrationEntryID(at: endpoint, token: token) {
            retire = try await !deleteRegistration(at: endpoint, token: token, entryID: entryID)
          } else {
            retire = false
          }
        }
        if retire {
          // Deactivating a user does not stop its webhook either, so clear the push target and
          // subscriptions before the session is revoked.
          var retired = false
          if let registration = deviceRegistration {
            retired = await RegistrationCleanup.retireOnAny([endpoint]) {
              try await self.retireRegistration(at: $0, registration: registration)
            }
          }
          outcome = RegistrationCleanup.Outcome(retired: retired)
        }
        // The server may already have revoked the token when a retry runs, and the retry must still warn.
        var pending = self.credentials ?? credentials
        pending.pendingRevocation = endpoint
        pending.pendingOutcome = outcome
        try saveStoredCredentials(pending)
        self.credentials = pending
      }

      guard await revokeSession(at: [endpoint] + endpoints.filter { $0 != endpoint }, token: credentials.refreshToken) else {
        throw DoorbellCompanionError(localized("nativeRevokeSessionFailed"))
      }
    }
    let notice = notice(for: outcome)
    try clearLocalSession()
    return notice
  }

  private func notice(for outcome: RegistrationCleanup.Outcome) -> String? {
    switch outcome {
    case .none: return nil
    case .removable: return removableEntryNotice
    case .stillRegistered: return stillRegisteredNotice
    }
  }

  private var removableEntryNotice: String {
    localized("nativeRemovableEntry", name)
  }

  private var stillRegisteredNotice: String {
    localized("nativeStillRegistered", name)
  }

  /// Leaves a registration that this session cannot delete without a push target or doorbells.
  /// Returns true only when Home Assistant confirms both changes.
  private func retireRegistration(at endpoint: URL, registration: String) async throws -> Bool {
    let subscription: JSON = ["service": "notify.\(notifyService)", "doorbells": [:] as JSON]
    let sensor = try await webhook(at: endpoint, registration: registration, type: "register_sensor", data: [
      "type": "sensor", "unique_id": "doorbell_companion_subscription", "name": "Doorbell subscription",
      "entity_category": "diagnostic", "state": 0,
      "attributes": ["doorbell_companion_subscription": subscription],
    ])
    guard RegistrationCleanup.sensorCleared(sensor) else { return false }
    // Home Assistant ignores update_registration without the device fields, so send them all.
    let reply = try await webhook(at: endpoint, registration: registration, type: "update_registration",
                                  data: registrationInfo(appData: [:]))
    return RegistrationCleanup.registrationRetired(reply, appID: appID)
  }

  private func clearLocalSession() throws {
    try deleteStoredCredentials()
    refreshTask?.cancel()
    self.credentials = nil
    doorbells = []
    availableActions = []
    globalActions = []
    actionIcons = [:]
    localURL = nil
    externalURL = nil
    instanceID = nil
    localVerifier.clear()
    try Self.deleteWebhookSecret()
    webhookSecret = nil
    deviceRegistration = nil
    registeredPushToken = nil
    registrationServer = nil
    for key in ["doorbells", "available_actions", "global_actions", "action_icons", "local_url", "external_url", "instance_id", "ice_servers", "ice_servers_time",
                "synced_doorbell_subscription", "registration", "registered_push_token",
                "registration_server", "is_admin", "call_script", "user_id"] {
      defaults.removeObject(forKey: key)
    }
  }

  private func registrationEntryID(at endpoint: URL, token: String) async throws -> String? {
    var hassDeviceID: String?
    if let registration = deviceRegistration {
      do {
        let data = try await webhook(at: endpoint, registration: registration, type: "get_config")
        if !data.isEmpty {
          let config = try? JSONSerialization.jsonObject(with: data) as? JSON
          guard let id = config?["hass_device_id"] as? String, !id.isEmpty else {
            throw DoorbellCompanionError(localized("nativeUnknownRegistration"))
          }
          hassDeviceID = id
        }
      } catch let error as HAHTTPError where error.status == 404 || error.status == 410 {
        // Home Assistant may have removed the registration already.
      }
    }
    let socket = try await authorizedSocket(at: endpoint, token: token, session: session)
    defer { socket.close() }
    guard let devices = try await socket.command("config/device_registry/list") as? [JSON] else {
      throw DoorbellCompanionError(localized("nativeDeviceRegistryFailed"))
    }
    let matching = devices.filter { device in
      (device["identifiers"] as? [[String]])?.contains(["mobile_app", deviceID]) == true
    }
    if hassDeviceID == nil, matching.isEmpty { return nil }
    guard let hassDeviceID, let device = matching.first(where: { $0["id"] as? String == hassDeviceID }) else {
      throw DoorbellCompanionError(localized("nativeRegistrationMismatch"))
    }
    let entries = device["config_entries"] as? [String]
    let entryID = entries.map { $0.count == 1 ? $0[0] : "" } ?? device["config_entry_id"] as? String
    guard let entryID, !entryID.isEmpty else {
      throw DoorbellCompanionError(localized("nativeUnknownMobileApp"))
    }
    return entryID
  }

  /// Returns false when only an administrator may delete the entry.
  private func deleteRegistration(at endpoint: URL, token: String, entryID: String) async throws -> Bool {
    do {
      _ = try await request(at: endpoint, path: "api/config/config_entries/entry/\(entryID)",
                            token: token, method: "DELETE", allowMissing: true)
      return true
    } catch let error as HAHTTPError {
      if error.status == 401 || error.status == 403 { return false }
      throw error
    } catch {
      throw DoorbellCompanionError(localized("nativeDeleteRegistrationFailed"))
    }
  }

  private func revokeSession(at endpoints: [URL], token: String) async -> Bool {
    for endpoint in endpoints {
      do {
        let request = formRequest(at: endpoint, path: "auth/revoke", fields: ["token": token])
        let (data, response) = try await perform(request, at: endpoint)
        let status = (response as? HTTPURLResponse)?.statusCode
        if status == 200, data.isEmpty { return true }
        if status == 404 || status == 405 {
          let legacy = formRequest(at: endpoint, path: "auth/token", fields: ["token": token, "action": "revoke"])
          let (data, response) = try await perform(legacy, at: endpoint)
          if (response as? HTTPURLResponse)?.statusCode == 200, data.isEmpty { return true }
        }
      } catch {
        if Task.isCancelled { return false }
      }
    }
    return false
  }

  /// Races all deduplicated endpoints in parallel so cellular doesn't wait for a dead LAN timeout.
  private func reachableEndpoint(token: String) async throws -> URL {
    let candidates = endpoints
    guard !candidates.isEmpty else { throw DoorbellCompanionError(localized("nativeReachFailed")) }
    if candidates.count == 1 {
      _ = try await request(at: candidates[0], path: "api/", token: token)
      return candidates[0]
    }
    let winner = await withTaskGroup(of: URL?.self, returning: URL?.self) { group in
      for endpoint in candidates {
        group.addTask { @MainActor [self] in
          guard (try? await self.request(at: endpoint, path: "api/", token: token)) != nil else { return nil }
          return endpoint
        }
      }
      for await result in group {
        if let result {
          group.cancelAll()
          return result
        }
      }
      return nil
    }
    try Task.checkCancellation()
    guard let winner else { throw DoorbellCompanionError(localized("nativeReachFailed")) }
    return winner
  }

  func doorbellPreview(camera: String) async throws -> Data? {
    guard !pendingDisconnect, doorbells.contains(where: { $0.camera == camera && $0.enabled }) else {
      return nil
    }
    let token = try await accessToken()
    let candidates = endpoints
    let endpoint = candidates.count == 1 ? candidates[0] : try await reachableEndpoint(token: token)
    return try await snapshot(at: endpoint, camera: camera, token: token)
  }

  func snapshot(at endpoint: URL, camera: String, token: String) async throws -> Data {
    let timer = TransferTimer()
    let data = try await request(at: endpoint, path: "api/camera_proxy/\(camera)", token: token, delegate: timer)
    // The download crossed the same path a call takes, so it measures this network.
    if let metrics = timer.metrics, let start = metrics.responseStartDate, let end = metrics.responseEndDate,
       let kbps = StreamSpeed.probeKbps(bytes: Int(metrics.countOfResponseBodyBytesReceived),
                                        millis: Int(end.timeIntervalSince(start) * 1000)) {
      StreamSpeed.recordProbe(kbps)
    }
    return data
  }

  /// Plain-HTTP addresses other than the sign-in URL must confirm the Home Assistant instance ID over mDNS
  /// before they receive credentials. HTTPS requests in the same race never wait.
  private func perform(_ request: URLRequest, at endpoint: URL,
                       delegate: URLSessionTaskDelegate? = nil) async throws -> (Data, URLResponse) {
    guard await verifyLocalEndpoint(endpoint) else { throw URLError(.cannotConnectToHost) }
    return try await session.data(for: request, delegate: delegate)
  }

  private func verifyLocalEndpoint(_ endpoint: URL) async -> Bool {
    guard Self.needsVerification(endpoint, signInURL: url) else { return true }
    guard let host = endpoint.host, !host.isEmpty else { return false }
    guard let instanceID, !instanceID.isEmpty else {
      fetchInstanceIDInBackground()
      return false
    }
    return await localVerifier.isVerified(host: host, instanceID: instanceID)
  }

  private func unverifiedLocalTargets() -> [(host: String, instanceID: String)] {
    guard let instanceID, !instanceID.isEmpty else { return [] }
    return endpoints.compactMap { endpoint in
      guard Self.needsVerification(endpoint, signInURL: url),
            let host = endpoint.host, !host.isEmpty else { return nil }
      return (host: host, instanceID: instanceID)
    }
  }

  /// Installs from before local verification have no instance ID; fetch it in the background, at most once a minute.
  private func fetchInstanceIDInBackground() {
    guard instanceID == nil, let registration = deviceRegistration, !registration.isEmpty else { return }
    let now = ProcessInfo.processInfo.systemUptime
    guard now - instanceIDFetchedAt >= 60 else { return }
    instanceIDFetchedAt = now
    let trusted = endpoints.filter { !Self.needsVerification($0, signInURL: url) }
    guard !trusted.isEmpty else { return }
    Task { @MainActor [weak self] in
      guard let self else { return }
      for endpoint in trusted {
        await self.saveInstanceID(at: endpoint, registration: registration)
        if self.instanceID != nil { break }
      }
    }
  }

  nonisolated static func needsVerification(_ endpoint: URL, signInURL: URL?) -> Bool {
    guard endpoint.scheme?.lowercased() == "http" else { return false }
    guard let endpointOrigin = origin(of: endpoint) else { return true }
    return endpointOrigin != signInURL.flatMap(origin(of:))
  }

  nonisolated static func origin(of url: URL) -> String? {
    guard let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased(), !host.isEmpty else {
      return nil
    }
    let port = url.port ?? (scheme == "https" ? 443 : 80)
    return "\(scheme)://\(host):\(port)"
  }

  private func saveInstanceID(at endpoint: URL, registration: String) async {
    guard let data = try? await webhook(at: endpoint, registration: registration, type: "get_config"),
          let config = (try? JSONSerialization.jsonObject(with: data)) as? JSON,
          let id = config["instance_id"] as? String, !id.isEmpty else { return }
    instanceID = id
    defaults.set(id, forKey: "instance_id")
    localVerifier.precheck()
  }

  private func saveDoorbells() {
    defaults.set(try? JSONEncoder().encode(doorbells), forKey: "doorbells")
  }

  /// Sends a Mobile App webhook command, encrypted once this phone holds the registration key,
  /// and returns the reply decrypted. Plain commands only go out before
  /// [enableWebhookEncryption] has run for an older registration.
  private func webhook(at endpoint: URL, registration: String, type: String, data: JSON? = nil) async throws -> Data {
    var command: JSON = ["type": type]
    let key = webhookSecret.flatMap(Self.webhookKey)
    if let key {
      let plain = try JSONSerialization.data(withJSONObject: data ?? [:])
      command["encrypted"] = true
      command["encrypted_data"] = Data(SecretBox.seal(Array(plain), key: key)).base64EncodedString()
    } else if let data {
      command["data"] = data
    }
    let reply = try await request(at: endpoint, path: "api/webhook/\(registration)", json: command)
    guard let key, let object = (try? JSONSerialization.jsonObject(with: reply)) as? JSON,
          object["encrypted"] as? Bool == true else { return reply }
    guard let sealed = (object["encrypted_data"] as? String).flatMap({ Data(base64Encoded: $0) }),
          let opened = SecretBox.open(Array(sealed), key: key) else {
      throw DoorbellCompanionError("Could not read Home Assistant's reply")
    }
    return Data(opened)
  }

  /// Turns on encryption for a registration made by a version without it. False when the
  /// registration is gone or someone else already enabled it: this phone must register again.
  private func enableWebhookEncryption(at endpoint: URL, registration: String) async throws -> Bool {
    let reply: Data
    do {
      reply = try await request(at: endpoint, path: "api/webhook/\(registration)", json: ["type": "enable_encryption"])
    } catch let error as HAHTTPError where [400, 404, 410].contains(error.status) {
      return false
    }
    guard let secret = ((try? JSONSerialization.jsonObject(with: reply)) as? JSON)?["secret"] as? String,
          Self.webhookKey(secret) != nil else {
      throw DoorbellCompanionError("Could not secure this phone's Home Assistant registration")
    }
    try Self.saveWebhookSecret(secret)
    webhookSecret = secret
    return true
  }

  /// The 32-byte secretbox key: Home Assistant sends it as 64 hex characters.
  private nonisolated static func webhookKey(_ secret: String) -> [UInt8]? {
    let chars = Array(secret.utf8)
    guard chars.count == 2 * SecretBox.keySize else { return nil }
    var key: [UInt8] = []
    for i in stride(from: 0, to: chars.count, by: 2) {
      guard let byte = UInt8(String(decoding: chars[i...i + 1], as: UTF8.self), radix: 16) else { return nil }
      key.append(byte)
    }
    return key
  }

  private func request(at url: URL, path: String, token: String? = nil, json: JSON? = nil,
                       method: String? = nil, allowMissing: Bool = false,
                       delegate: URLSessionTaskDelegate? = nil) async throws -> Data {
    var request = URLRequest(url: url.appendingPathComponent(path), timeoutInterval: 8)
    request.httpMethod = method ?? (json == nil ? "GET" : "POST")
    if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
    if let json {
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
      request.httpBody = try JSONSerialization.data(withJSONObject: json)
    }
    let (data, response) = try await perform(request, at: url, delegate: delegate)
    guard let status = (response as? HTTPURLResponse)?.statusCode else { throw URLError(.badServerResponse) }
    // The automation editor returns 400 for an automation that is already absent.
    let missingAutomation = allowMissing && status == 400 &&
      (path.hasPrefix("api/config/automation/") || path.hasPrefix("api/config/script/")) &&
      (try? JSONSerialization.jsonObject(with: data) as? JSON)?["message"] as? String == "Resource not found"
    guard (200..<300).contains(status) || (allowMissing && status == 404) || missingAutomation else {
      // Webhook IDs are credentials. Avoid including the request URL in an error.
      throw HAHTTPError(status: status)
    }
    return data
  }

  private func formRequest(at url: URL, path: String, fields: [String: String]) -> URLRequest {
    var request = URLRequest(url: url.appendingPathComponent(path), timeoutInterval: 8)
    request.httpMethod = "POST"
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
    request.httpBody = Data(fields.map { key, value in
      "\(key)=\(value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")"
    }.joined(separator: "&").utf8)
    return request
  }

  private func tokenResponse(url: URL, fields: [String: String]) async throws -> JSON {
    let request = formRequest(at: url, path: "auth/token", fields: fields)
    // Sign-in uses the URL as entered. Token refreshes go through the local-address check.
    let result: (Data, URLResponse)
    if fields["grant_type"] == "authorization_code" {
      result = try await session.data(for: request)
    } else {
      result = try await perform(request, at: url)
    }
    let (data, response) = result
    if fields["grant_type"] == "refresh_token", (response as? HTTPURLResponse)?.statusCode == 400,
       let body = (try? JSONSerialization.jsonObject(with: data)) as? JSON,
       body["error"] as? String == "invalid_grant" {
      throw HARefreshRejectedError()
    }
    guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode),
          let result = try JSONSerialization.jsonObject(with: data) as? JSON else {
      throw DoorbellCompanionError(localized("nativeSignInFailed"))
    }
    return result
  }

  private static let keychainQuery: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "nl.niek.doorbellcompanion.home-assistant",
    kSecAttrAccount as String: "oauth",
  ]

  private static func loadCredentials() -> HACredentials? {
    var query = keychainQuery
    query[kSecReturnData as String] = true
    var item: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
          let data = item as? Data else { return nil }
    return try? JSONDecoder().decode(HACredentials.self, from: data)
  }

  private static func saveCredentials(_ credentials: HACredentials) throws {
    let data = try JSONEncoder().encode(credentials)
    let attributes: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    var status = SecItemUpdate(keychainQuery as CFDictionary, attributes as CFDictionary)
    if status == errSecItemNotFound {
      status = SecItemAdd(keychainQuery.merging(attributes) { _, new in new } as CFDictionary, nil)
    }
    guard status == errSecSuccess else { throw DoorbellCompanionError(localized("iosSaveSignInFailed")) }
  }

  private static let webhookSecretQuery: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "nl.niek.doorbellcompanion.home-assistant",
    kSecAttrAccount as String: "mobile-app-webhook",
  ]

  private static func loadWebhookSecret() -> String? {
    var query = webhookSecretQuery
    query[kSecReturnData as String] = true
    var item: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
          let data = item as? Data else { return nil }
    return String(data: data, encoding: .utf8)
  }

  private static func saveWebhookSecret(_ secret: String) throws {
    let attributes: [String: Any] = [
      kSecValueData as String: Data(secret.utf8),
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    var status = SecItemUpdate(webhookSecretQuery as CFDictionary, attributes as CFDictionary)
    if status == errSecItemNotFound {
      status = SecItemAdd(webhookSecretQuery.merging(attributes) { _, new in new } as CFDictionary, nil)
    }
    guard status == errSecSuccess else { throw DoorbellCompanionError("Could not save this phone's Home Assistant key") }
  }

  private static func deleteWebhookSecret() throws {
    let status = SecItemDelete(webhookSecretQuery as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw DoorbellCompanionError("Could not clear this phone's Home Assistant key. Try Disconnect again.")
    }
  }

  private static func deleteCredentials() throws {
    let status = SecItemDelete(keychainQuery as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw DoorbellCompanionError(localized("iosClearSignInFailed"))
    }
  }
}

@MainActor
final class HASocket {
  private let task: URLSessionWebSocketTask
  private var nextID = 0

  init(baseURL: URL, session: URLSession) {
    var components = URLComponents(url: baseURL.appendingPathComponent("api/websocket"),
                                   resolvingAgainstBaseURL: false)!
    components.scheme = baseURL.scheme == "http" ? "ws" : "wss"
    task = session.webSocketTask(with: URLRequest(url: components.url!, timeoutInterval: 8))
    task.resume()
  }

  func close() { task.cancel(with: .goingAway, reason: nil) }

  func send(_ object: JSON) async throws {
    let data = try JSONSerialization.data(withJSONObject: object)
    try await task.send(.string(String(decoding: data, as: UTF8.self)))
  }

  func receive() async throws -> JSON {
    try await withTaskCancellationHandler {
      let data: Data
      switch try await task.receive() {
      case .string(let value): data = Data(value.utf8)
      case .data(let value): data = value
      @unknown default: throw DoorbellCompanionError(localized("nativeConnectionFailed"))
      }
      guard let result = try JSONSerialization.jsonObject(with: data) as? JSON else {
        throw DoorbellCompanionError(localized("nativeConnectionFailed"))
      }
      return result
    } onCancel: {
      task.cancel(with: .goingAway, reason: nil)
    }
  }

  func command(_ type: String, fields: JSON = [:]) async throws -> Any? {
    let results = try await pipeline([(type: type, fields: fields, required: true)])
    return results.first ?? nil
  }

  /// Sends all commands immediately and collects their results in a single RTT.
  func pipeline(_ requests: [(type: String, fields: JSON, required: Bool)]) async throws -> [Any?] {
    guard !requests.isEmpty else { return [] }
    var idToIndex: [Int: Int] = [:]
    for (index, req) in requests.enumerated() {
      let id = try await sendCommand(req.type, fields: req.fields)
      idToIndex[id] = index
    }
    var results = Array<Any?>(repeating: nil, count: requests.count)
    var remaining = idToIndex.count
    while remaining > 0 {
      try Task.checkCancellation()
      let message = try await receive()
      guard message["type"] as? String == "result",
            let id = message["id"] as? Int,
            let index = idToIndex.removeValue(forKey: id) else { continue }
      remaining -= 1
      if message["success"] as? Bool == true {
        results[index] = message["result"]
      } else if requests[index].required {
        NSLog("Doorbell Companion: Home Assistant rejected %@", requests[index].type)
        throw DoorbellCompanionError(localized("nativeConnectionFailed"))
      }
    }
    return results
  }

  func sendCommand(_ type: String, fields: JSON) async throws -> Int {
    let id = reserveID()
    try await send(id: id, type: type, fields: fields)
    return id
  }

  /// Takes the next message ID now, so the caller can record it before the send completes.
  func reserveID() -> Int {
    nextID += 1
    return nextID
  }

  func send(id: Int, type: String, fields: JSON) async throws {
    var message = fields
    message["type"] = type
    message["id"] = id
    try await send(message)
  }
}

/// Confirms that a plain-HTTP address is the signed-in Home Assistant before it receives credentials.
/// Home Assistant's mDNS service record includes `uuid=<instance ID>`. Results are cached for the active
/// network path, prechecked on network changes, cleared when the app enters the background (so suspension
/// never carries trust to another Wi-Fi), and coalesced across concurrent callers.
@MainActor
final class LocalHomeAssistant {
  private static let backgroundNotification = Notification.Name("UIApplicationDidEnterBackgroundNotification")

  @MainActor
  private final class ProbeEntry {
    let generation: Int
    var task: Task<Void, Never>?
    private var continuations: [UUID: CheckedContinuation<Bool, Never>] = [:]
    private var result: Bool?
    private let onEmptyCancel: () -> Void

    init(generation: Int, onEmptyCancel: @escaping () -> Void) {
      self.generation = generation
      self.onEmptyCancel = onEmptyCancel
    }

    func wait() async -> Bool {
      if let result { return result }
      if Task.isCancelled { return false }
      let id = UUID()
      return await withTaskCancellationHandler {
        await withCheckedContinuation { continuation in
          if let result {
            continuation.resume(returning: result)
          } else if Task.isCancelled {
            continuation.resume(returning: false)
          } else {
            continuations[id] = continuation
          }
        }
      } onCancel: {
        Task { @MainActor in
          self.cancelWaiter(id)
        }
      }
    }

    private func cancelWaiter(_ id: UUID) {
      if let continuation = continuations.removeValue(forKey: id) {
        continuation.resume(returning: false)
      }
      if continuations.isEmpty && result == nil {
        task?.cancel()
        result = false
        onEmptyCancel()
      }
    }

    func resolve(_ value: Bool) {
      guard result == nil else { return }
      result = value
      let pending = continuations.values
      continuations.removeAll()
      for continuation in pending {
        continuation.resume(returning: value)
      }
    }

    func cancelAll() {
      task?.cancel()
      resolve(false)
    }
  }

  private let monitor = NWPathMonitor()
  private let monitorQueue = DispatchQueue(label: "nl.niek.doorbellcompanion.local-network")
  private var watching = false
  private var currentPath: NWPath?
  private var generation = 0
  private var verified: [String: TimeInterval] = [:]
  private var inFlight: [String: ProbeEntry] = [:]
  private var targetsProvider: (() -> [(host: String, instanceID: String)])?
  private var backgroundObserver: NSObjectProtocol?

  var port: UInt16 = 5353
  var retryDelaysNs: [UInt64] = [0, 100_000_000, 300_000_000]
  var probeTimeoutNs: UInt64 = 800_000_000
  var cacheTTL: TimeInterval = 30

  deinit {
    monitor.cancel()
    if let backgroundObserver {
      NotificationCenter.default.removeObserver(backgroundObserver)
    }
  }

  func watch(targets: @escaping () -> [(host: String, instanceID: String)]) {
    targetsProvider = targets
    guard !watching else { return }
    watching = true
    backgroundObserver = NotificationCenter.default.addObserver(
      forName: Self.backgroundNotification, object: nil, queue: .main
    ) { [weak self] _ in
      Task { @MainActor in self?.clear() }
    }
    monitor.pathUpdateHandler = { [weak self] path in
      Task { @MainActor in self?.handlePathUpdate(path) }
    }
    monitor.start(queue: monitorQueue)
  }

  func precheck() {
    guard let targets = targetsProvider?() else { return }
    for target in targets where !target.instanceID.isEmpty {
      Task { @MainActor [weak self] in
        _ = await self?.isVerified(host: target.host, instanceID: target.instanceID)
      }
    }
  }

  func clear() {
    generation += 1
    verified.removeAll()
    let active = inFlight.values
    inFlight.removeAll()
    for entry in active { entry.cancelAll() }
  }

  func isVerified(host: String, instanceID: String) async -> Bool {
    guard !host.isEmpty, !instanceID.isEmpty, !Task.isCancelled else { return false }
    if watching {
      let livePath = monitor.currentPath
      if let currentPath, livePath != currentPath {
        handlePathUpdate(livePath)
      }
    }
    let key = "\(host.lowercased())/\(instanceID)"
    let now = ProcessInfo.processInfo.systemUptime
    if let verifiedAt = verified[key], now - verifiedAt < cacheTTL {
      return true
    }
    if let existing = inFlight[key] {
      return await existing.wait()
    }
    let started = generation
    var entryRef: ProbeEntry?
    let entry = ProbeEntry(generation: started) { [weak self] in
      guard let self, let entryRef, self.inFlight[key] === entryRef else { return }
      self.inFlight.removeValue(forKey: key)
    }
    entryRef = entry
    inFlight[key] = entry
    let probePort = port
    let delays = retryDelaysNs
    let timeout = probeTimeoutNs
    entry.task = Task { [weak self] in
      let confirmed = await Self.probe(
        host: host, port: probePort, instanceID: instanceID, delaysNs: delays, timeoutNs: timeout
      )
      guard let self else {
        entry.resolve(false)
        return
      }
      if self.inFlight[key] === entry {
        self.inFlight.removeValue(forKey: key)
      }
      // A check that started before a network or lifecycle change says nothing about the current network.
      let valid = confirmed && self.generation == started
      if valid {
        self.verified[key] = ProcessInfo.processInfo.systemUptime
      }
      entry.resolve(valid)
    }
    return await entry.wait()
  }

  private func handlePathUpdate(_ path: NWPath) {
    if currentPath == nil {
      currentPath = path
      if path.status == .satisfied { precheck() }
      return
    }
    guard path != currentPath else { return }
    currentPath = path
    clear()
    if path.status == .satisfied { precheck() }
  }

  /// Sends staggered legacy-unicast mDNS PTR queries on fresh UDP sockets so a dropped first packet recovers quickly.
  nonisolated static func probe(
    host: String,
    port: UInt16 = 5353,
    instanceID: String,
    delaysNs: [UInt64] = [0, 100_000_000, 300_000_000],
    timeoutNs: UInt64 = 800_000_000
  ) async -> Bool {
    let expected = expectedTxtEntry(instanceID)
    return await withTaskGroup(of: Bool?.self) { group in
      for delay in delaysNs {
        group.addTask {
          if delay > 0 {
            do { try await Task.sleep(nanoseconds: delay) }
            catch { return false }
          }
          return await queryOnce(host: host, port: port, expected: expected)
        }
      }
      group.addTask {
        try? await Task.sleep(nanoseconds: timeoutNs)
        return nil
      }
      var pending = delaysNs.count
      for await outcome in group {
        if outcome == true {
          group.cancelAll()
          return true
        }
        if outcome == nil {
          group.cancelAll()
          return false
        }
        pending -= 1
        if pending == 0 {
          group.cancelAll()
          return false
        }
      }
      return false
    }
  }

  nonisolated private static func queryOnce(host: String, port: UInt16, expected: Data) async -> Bool {
    guard !Task.isCancelled, let nwPort = NWEndpoint.Port(rawValue: port) else { return false }
    let queue = DispatchQueue(label: "nl.niek.doorbellcompanion.mdns-probe")
    let connection = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .udp)
    let packet = buildQueryPacket()

    return await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        queue.async {
          var resumed = false
          func finish(_ value: Bool) {
            guard !resumed else { return }
            resumed = true
            connection.stateUpdateHandler = nil
            connection.cancel()
            continuation.resume(returning: value)
          }
          if Task.isCancelled {
            finish(false)
            return
          }
          func receiveNext() {
            connection.receiveMessage { data, _, _, error in
              if let data, isMatchingReply(data, expected: expected) {
                finish(true)
              } else if error != nil {
                finish(false)
              } else if !resumed {
                receiveNext()
              }
            }
          }
          connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
              // Arm receive before sending so a fast LAN reply cannot beat receiveMessage registration.
              receiveNext()
              connection.send(content: packet, completion: .contentProcessed { error in
                if error != nil { finish(false) }
              })
            case .waiting, .failed, .cancelled:
              finish(false)
            default:
              break
            }
          }
          connection.start(queue: queue)
        }
      }
    } onCancel: {
      connection.cancel()
    }
  }

  nonisolated static func buildQueryPacket(id: UInt16 = UInt16.random(in: 0...UInt16.max)) -> Data {
    var packet = Data([UInt8(id >> 8), UInt8(id & 0xff), 0, 0, 0, 1, 0, 0, 0, 0, 0, 0])
    for label in ["_home-assistant", "_tcp", "local"] {
      packet.append(UInt8(label.utf8.count))
      packet.append(contentsOf: label.utf8)
    }
    packet.append(contentsOf: [0, 0, 12, 0, 1]) // PTR, IN
    return packet
  }

  nonisolated static func expectedTxtEntry(_ instanceID: String) -> Data {
    let raw = Data("uuid=\(instanceID)".utf8)
    return raw.count <= 255 ? Data([UInt8(raw.count)]) + raw : raw
  }

  nonisolated static func isMatchingReply(_ packet: Data, expected: Data) -> Bool {
    guard packet.count >= 12, (packet[packet.startIndex + 2] & 0x80) != 0 else { return false }
    return packet.dropFirst(12).range(of: expected) != nil
  }
}

// MARK: - Mobile App webhook encryption

/// NaCl `crypto_secretbox` (XSalsa20 and Poly1305), which Home Assistant uses for Mobile App
/// webhooks once a registration supports encryption. Apple's frameworks have no XSalsa20, so this
/// follows TweetNaCl, the reference the Android app also uses. Sealed messages are the 24-byte
/// nonce, the 16-byte tag and the ciphertext, as PyNaCl's `SecretBox.encrypt` returns them.
enum SecretBox {
  static let keySize = 32
  static let nonceSize = 24
  static let tagSize = 16

  static func seal(_ message: [UInt8], key: [UInt8]) -> [UInt8] {
    var generator = SystemRandomNumberGenerator()
    let nonce = (0..<nonceSize).map { _ in UInt8.random(in: .min ... .max, using: &generator) }
    return nonce + seal(message, key: key, nonce: nonce)
  }

  /// The tag and ciphertext for `message`, without the nonce.
  static func seal(_ message: [UInt8], key: [UInt8], nonce: [UInt8]) -> [UInt8] {
    precondition(key.count == keySize && nonce.count == nonceSize)
    let stream = xsalsa20(count: 32 + message.count, key: key, nonce: nonce)
    let ciphertext = (0..<message.count).map { message[$0] ^ stream[32 + $0] }
    return poly1305(ciphertext, key: Array(stream[0..<32])) + ciphertext
  }

  /// The message inside `sealed` (nonce, tag, ciphertext), or nil when it was not sealed with `key`.
  static func open(_ sealed: [UInt8], key: [UInt8]) -> [UInt8]? {
    guard key.count == keySize, sealed.count >= nonceSize + tagSize else { return nil }
    let nonce = Array(sealed[0..<nonceSize])
    let tag = Array(sealed[nonceSize..<nonceSize + tagSize])
    let ciphertext = Array(sealed[(nonceSize + tagSize)...])
    let stream = xsalsa20(count: 32 + ciphertext.count, key: key, nonce: nonce)
    let expected = poly1305(ciphertext, key: Array(stream[0..<32]))
    var difference: UInt8 = 0
    for i in 0..<tagSize { difference |= expected[i] ^ tag[i] }
    guard difference == 0 else { return nil }
    return (0..<ciphertext.count).map { ciphertext[$0] ^ stream[32 + $0] }
  }

  private static let sigma: [UInt8] = Array("expand 32-byte k".utf8)

  private static func load32(_ b: [UInt8], _ i: Int) -> UInt32 {
    UInt32(b[i]) | UInt32(b[i + 1]) << 8 | UInt32(b[i + 2]) << 16 | UInt32(b[i + 3]) << 24
  }

  private static func store32(_ v: UInt32, into out: inout [UInt8], at i: Int) {
    out[i] = UInt8(truncatingIfNeeded: v)
    out[i + 1] = UInt8(truncatingIfNeeded: v >> 8)
    out[i + 2] = UInt8(truncatingIfNeeded: v >> 16)
    out[i + 3] = UInt8(truncatingIfNeeded: v >> 24)
  }

  /// The Salsa20 core on a 16-byte input. HSalsa20 (`hash`) returns 32 bytes without the final
  /// addition; Salsa20 returns the 64-byte block.
  private static func core(_ input: [UInt8], key: [UInt8], hash: Bool) -> [UInt8] {
    var j = [UInt32](repeating: 0, count: 16)
    j[0] = load32(sigma, 0); j[5] = load32(sigma, 4); j[10] = load32(sigma, 8); j[15] = load32(sigma, 12)
    for i in 0..<4 {
      j[1 + i] = load32(key, 4 * i)
      j[11 + i] = load32(key, 16 + 4 * i)
      j[6 + i] = load32(input, 4 * i)
    }
    var x = j
    func quarter(_ a: Int, _ b: Int, _ c: Int, _ d: Int) {
      x[b] ^= (x[a] &+ x[d]).rotatedLeft(7)
      x[c] ^= (x[b] &+ x[a]).rotatedLeft(9)
      x[d] ^= (x[c] &+ x[b]).rotatedLeft(13)
      x[a] ^= (x[d] &+ x[c]).rotatedLeft(18)
    }
    for _ in 0..<10 {
      quarter(0, 4, 8, 12); quarter(5, 9, 13, 1); quarter(10, 14, 2, 6); quarter(15, 3, 7, 11)
      quarter(0, 1, 2, 3); quarter(5, 6, 7, 4); quarter(10, 11, 8, 9); quarter(15, 12, 13, 14)
    }
    if hash {
      var out = [UInt8](repeating: 0, count: 32)
      for (n, i) in [0, 5, 10, 15, 6, 7, 8, 9].enumerated() { store32(x[i], into: &out, at: 4 * n) }
      return out
    }
    var out = [UInt8](repeating: 0, count: 64)
    for i in 0..<16 { store32(x[i] &+ j[i], into: &out, at: 4 * i) }
    return out
  }

  private static func xsalsa20(count: Int, key: [UInt8], nonce: [UInt8]) -> [UInt8] {
    let subkey = core(Array(nonce[0..<16]), key: key, hash: true)
    var block = Array(nonce[16..<24]) + [UInt8](repeating: 0, count: 8)
    var stream: [UInt8] = []
    stream.reserveCapacity(count + 64)
    while stream.count < count {
      stream += core(block, key: subkey, hash: false)
      for i in 8..<16 {
        block[i] &+= 1
        if block[i] != 0 { break }
      }
    }
    return Array(stream[0..<count])
  }

  /// Poly1305 with 26-bit limbs (poly1305-donna).
  private static func poly1305(_ message: [UInt8], key: [UInt8]) -> [UInt8] {
    let mask: UInt32 = 0x3ff_ffff
    let r0 = load32(key, 0) & 0x3ff_ffff
    let r1 = (load32(key, 3) >> 2) & 0x3ff_ff03
    let r2 = (load32(key, 6) >> 4) & 0x3ff_c0ff
    let r3 = (load32(key, 9) >> 6) & 0x3f0_3fff
    let r4 = (load32(key, 12) >> 8) & 0x00f_ffff
    let s1 = r1 * 5, s2 = r2 * 5, s3 = r3 * 5, s4 = r4 * 5
    var h0: UInt32 = 0, h1: UInt32 = 0, h2: UInt32 = 0, h3: UInt32 = 0, h4: UInt32 = 0
    var offset = 0
    while offset < message.count {
      var block = [UInt8](repeating: 0, count: 17)
      let length = min(16, message.count - offset)
      for i in 0..<length { block[i] = message[offset + i] }
      let hibit: UInt32
      if length == 16 {
        hibit = 1 << 24
      } else {
        block[length] = 1
        hibit = 0
      }
      offset += length
      h0 &+= load32(block, 0) & mask
      h1 &+= (load32(block, 3) >> 2) & mask
      h2 &+= (load32(block, 6) >> 4) & mask
      h3 &+= (load32(block, 9) >> 6) & mask
      h4 &+= (load32(block, 12) >> 8) | hibit
      func mul(_ a: UInt32, _ b: UInt32) -> UInt64 { UInt64(a) * UInt64(b) }
      let d0 = mul(h0, r0) + mul(h1, s4) + mul(h2, s3) + mul(h3, s2) + mul(h4, s1)
      var d1 = mul(h0, r1) + mul(h1, r0) + mul(h2, s4) + mul(h3, s3) + mul(h4, s2)
      var d2 = mul(h0, r2) + mul(h1, r1) + mul(h2, r0) + mul(h3, s4) + mul(h4, s3)
      var d3 = mul(h0, r3) + mul(h1, r2) + mul(h2, r1) + mul(h3, r0) + mul(h4, s4)
      var d4 = mul(h0, r4) + mul(h1, r3) + mul(h2, r2) + mul(h3, r1) + mul(h4, r0)
      var c = UInt32(truncatingIfNeeded: d0 >> 26); h0 = UInt32(truncatingIfNeeded: d0) & mask
      d1 += UInt64(c); c = UInt32(truncatingIfNeeded: d1 >> 26); h1 = UInt32(truncatingIfNeeded: d1) & mask
      d2 += UInt64(c); c = UInt32(truncatingIfNeeded: d2 >> 26); h2 = UInt32(truncatingIfNeeded: d2) & mask
      d3 += UInt64(c); c = UInt32(truncatingIfNeeded: d3 >> 26); h3 = UInt32(truncatingIfNeeded: d3) & mask
      d4 += UInt64(c); c = UInt32(truncatingIfNeeded: d4 >> 26); h4 = UInt32(truncatingIfNeeded: d4) & mask
      h0 &+= c &* 5; c = h0 >> 26; h0 &= mask
      h1 &+= c
    }
    var c = h1 >> 26; h1 &= mask
    h2 &+= c; c = h2 >> 26; h2 &= mask
    h3 &+= c; c = h3 >> 26; h3 &= mask
    h4 &+= c; c = h4 >> 26; h4 &= mask
    h0 &+= c &* 5; c = h0 >> 26; h0 &= mask
    h1 &+= c
    var g0 = h0 &+ 5; c = g0 >> 26; g0 &= mask
    var g1 = h1 &+ c; c = g1 >> 26; g1 &= mask
    var g2 = h2 &+ c; c = g2 >> 26; g2 &= mask
    var g3 = h3 &+ c; c = g3 >> 26; g3 &= mask
    var g4 = h4 &+ c &- (1 << 26)
    var select = (g4 >> 31) &- 1
    g0 &= select; g1 &= select; g2 &= select; g3 &= select; g4 &= select
    select = ~select
    h0 = (h0 & select) | g0
    h1 = (h1 & select) | g1
    h2 = (h2 & select) | g2
    h3 = (h3 & select) | g3
    h4 = (h4 & select) | g4
    let w0 = h0 | (h1 << 26)
    let w1 = (h1 >> 6) | (h2 << 20)
    let w2 = (h2 >> 12) | (h3 << 14)
    let w3 = (h3 >> 18) | (h4 << 8)
    var f = UInt64(w0) + UInt64(load32(key, 16))
    var out = [UInt8](repeating: 0, count: 16)
    store32(UInt32(truncatingIfNeeded: f), into: &out, at: 0)
    f = UInt64(w1) + UInt64(load32(key, 20)) + (f >> 32)
    store32(UInt32(truncatingIfNeeded: f), into: &out, at: 4)
    f = UInt64(w2) + UInt64(load32(key, 24)) + (f >> 32)
    store32(UInt32(truncatingIfNeeded: f), into: &out, at: 8)
    f = UInt64(w3) + UInt64(load32(key, 28)) + (f >> 32)
    store32(UInt32(truncatingIfNeeded: f), into: &out, at: 12)
    return out
  }
}

private extension UInt32 {
  func rotatedLeft(_ n: UInt32) -> UInt32 { (self << n) | (self >> (32 - n)) }
}

/// Keeps the timing of one request, to measure how fast its body downloaded.
final class TransferTimer: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
  private(set) var metrics: URLSessionTaskTransactionMetrics?

  func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
    self.metrics = metrics.transactionMetrics.last
  }
}

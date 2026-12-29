import Foundation
import IOKit.hid

// The parent holds stdin open only while the microphone key is assigned.
// Closing the app (including a crash) closes the pipe and restores the original mapping.
typealias Mapping = [String: Int]
let source = "HIDKeyboardModifierMappingSrc"
let destination = "HIDKeyboardModifierMappingDst"
let voice = 0xC_0000_00CF
let f20 = 0x7_0000_006F
let rule = [source: voice, destination: f20]
let property = "UserKeyMapping" as CFString
let client = IOHIDEventSystemClientCreateSimpleClient(nil)

func send(_ message: String) {
  FileHandle.standardOutput.write(Data((message + "\n").utf8))
}
func keyboard() -> IOHIDServiceClient? {
  let services = IOHIDEventSystemClientCopyServices(client) as? [IOHIDServiceClient] ?? []
  return services.first {
    IOHIDServiceClientConformsTo($0, 1, 6) != 0
      && IOHIDServiceClientCopyProperty($0, "Built-In" as CFString) as? Bool == true
  }
}
func readRules(_ keyboard: IOHIDServiceClient) -> [Mapping]? {
  guard let value = IOHIDServiceClientCopyProperty(keyboard, property) else { return [] }
  return value as? [Mapping]
}
func apply(_ rules: [Mapping], to keyboard: IOHIDServiceClient) -> Bool {
  IOHIDServiceClientSetProperty(keyboard, property, rules as NSArray)
    && readRules(keyboard) == rules
}
func install() -> String {
  guard let s = keyboard(), let old = readRules(s) else {
    return "Встроенная клавиатура недоступна"
  }
  if old.contains(where: { $0[source] == voice || $0[destination] == f20 || $0[source] == f20 }) {
    return "Клавиша диктовки или F20 уже переназначена"
  }
  guard apply(old + [rule], to: s) else {
    if readRules(s) == old + [rule] { _ = apply(old, to: s) }
    return "macOS не разрешила переназначить клавишу"
  }
  return "OK"
}
func restore() -> Bool {
  guard let s = keyboard() else { return true }
  guard var current = readRules(s) else { return false }
  guard let i = current.firstIndex(of: rule) else { return true }
  current.remove(at: i)
  return apply(current, to: s)
}
guard CommandLine.arguments.contains("--voice-key") else { exit(1) }
let result = install()
if result != "OK" {
  send(result)
  exit(1)
}
send("OK")
while let line = readLine() {
  if line == "wake", let s = keyboard(), let rules = readRules(s), !rules.contains(rule) {
    if install() != "OK" { exit(2) }
  }
}
exit(restore() ? 0 : 3)

import Foundation

for (k, _) in Combo.sides {
  let c = Combo.single(k)!
  precondition(c.singleCode == k)
  let roundTrip = try JSONDecoder().decode(Combo.self, from: JSONEncoder().encode(c))
  precondition(roundTrip == c)
}
precondition(Combo.single(61) != Combo.single(58))
precondition(Combo.standard.singleCode == nil)
var g = ModifierGesture()
func check(
  _ d: Bool, _ t: Double, _ n: UInt32, _ hold: Bool, _ expected: ModifierGesture.Action,
  _ other: Bool = false
) {
  let actual = g.update(down: d, other: other, count: n, now: t, hold: hold)
  precondition(actual == expected)
}
check(true, 0, 0, false, .ignore)
check(false, 0.12, 0, false, .tap)
check(false, 0.13, 0, false, .ignore)
check(true, 1, 1, false, .ignore)
check(false, 1.1, 2, false, .ignore)
check(true, 2, 2, false, .ignore, true)
check(false, 2.1, 2, false, .ignore)
check(true, 3, 2, true, .ignore)
check(true, 3.2, 2, true, .begin)
check(true, 3.4, 2, true, .ignore)
check(false, 3.6, 2, true, .end)
print("Modifier tests passed")

// The control: every line here must compile. If it doesn't, the setup is broken, and the
// failure cases would fail for the wrong reason.

import SQL

func valid() {
  _ = SQLRenderer().render(table.select([id, COUNT(*)]).where((age > 1) && active))
  _ = name == "x"
  _ = name.upper() == name.lower()
  _ = age.avg() > age
  _ = score >= id
  _ = name.like(name.lower())
  _ = age.between(id, age.max())
  _ = age.notBetween(1, 2)
  _ = age.isIn([id])
  _ = !active || active
  _ = name.coalesce(with: name.upper()).coalesce(with: "x")
  _ = table.delete(where: age < 1)
  _ = table.delete()
  _ = table.update(assignments: [age.set(name.length())], where: active)
}

// The control: every line here must compile. If it doesn't, the setup is broken, and the
// failure cases would fail for the wrong reason.

import SQL

func valid() {
  _ = SQLRenderer().render(Query { SELECT { User.id; COUNT(*) }; FROM(User.self); WHERE { active } })
  _ = Query {
    SELECT(*)
    FROM(User.self)
    JOIN(Post.self) { User.id == Post.userId }
    LEFT_JOIN(Post.as("p")) { User.id == Post.as("p").userId }
    WHERE {
      User.flag == true
      OR { User.email == nil; NOT { User.active } }
    }
  }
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
  _ = table.update(assignments: [email.set(nil), email.set(name), parentId.set(age.max())])
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { email == nil && email != "x" && email.isNot(name) && parentId > 1 }
  }
  _ = age == parentId && parentId == age && parentId.isIn([1]) && email.like("a%")
  let total: SQLExpression<Int> = age.sum().coalesce(with: 0)
  let lowered: SQLExpression<String> = email.lower().coalesce(with: name)
  _ = (total, lowered)
}

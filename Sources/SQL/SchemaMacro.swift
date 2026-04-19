@attached(member, names: arbitrary)
public macro Schema(
    name: String? = nil,
    primaryKey: [String] = [],
    ifNotExists: Bool = false
) = #externalMacro(module: "SQLMacrosPlugin", type: "SchemaMacro")

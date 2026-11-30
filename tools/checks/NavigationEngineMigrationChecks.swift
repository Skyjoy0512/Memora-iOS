import Foundation

@main
struct NavigationEngineMigrationChecks {
  static func main() {
    let defaults = UserDefaults.standard
    let engineKey = NavigationEngine.defaultsKey
    let migrationKey = NavigationEngine.migrationKey

    defaults.removeObject(forKey: engineKey)
    defaults.removeObject(forKey: migrationKey)
    NavigationEngine.migrateIfNeeded()
    precondition(defaults.string(forKey: engineKey) == NavigationEngine.reference.rawValue)
    precondition(defaults.integer(forKey: migrationKey) == NavigationEngine.migrationVersion)

    // An older Debug build wrote production as its implicit default.
    defaults.set(NavigationEngine.production.rawValue, forKey: engineKey)
    defaults.removeObject(forKey: migrationKey)
    NavigationEngine.migrateIfNeeded()
    precondition(defaults.string(forKey: engineKey) == NavigationEngine.reference.rawValue)
    precondition(defaults.integer(forKey: migrationKey) == NavigationEngine.migrationVersion)

    // A person who chooses production after the migration keeps it.
    defaults.set(NavigationEngine.production.rawValue, forKey: engineKey)
    NavigationEngine.migrateIfNeeded()
    precondition(defaults.string(forKey: engineKey) == NavigationEngine.production.rawValue)

    defaults.set(NavigationEngine.reference.rawValue, forKey: engineKey)
    NavigationEngine.migrateIfNeeded()
    precondition(defaults.string(forKey: engineKey) == NavigationEngine.reference.rawValue)

    defaults.removeObject(forKey: engineKey)
    defaults.removeObject(forKey: migrationKey)
    print("NavigationEngineMigrationChecks: passed (default, legacy production, explicit choices)")
  }
}

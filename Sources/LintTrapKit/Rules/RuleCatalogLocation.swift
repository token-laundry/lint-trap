import Foundation

/// Where the bundled rule files live.
public enum RuleCatalogLocation {
    /// The `rules` directory shipped inside the package, one JSON file per rule.
    public static var bundledRulesDirectory: URL? {
        Bundle.module.url(forResource: "rules", withExtension: nil)
    }
}

/// The line under a section's title that says what the section is for.
enum BookmarkSectionDescription {
    /// One item can be a single try, so the line stays until the section has two.
    static let itemsUntilHidden = 2

    static func text(_ text: String, itemCount: Int) -> String? {
        itemCount < itemsUntilHidden ? text : nil
    }
}

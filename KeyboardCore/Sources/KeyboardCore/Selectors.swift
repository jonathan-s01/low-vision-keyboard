import Foundation

extension KeySelector {
    /// Positions count from 0, so `odd: false` matches the first row or column.
    public func matches(_ key: Key, at position: KeyPosition) -> Bool {
        fatalError("not implemented")
    }

    /// The ids of every matching key, in layout order.
    public func keyIDs(in layout: KeyboardLayout) -> [String] {
        fatalError("not implemented")
    }

    /// A short name for a settings list. Rows and columns count from 1 here.
    public var title: String {
        fatalError("not implemented")
    }
}

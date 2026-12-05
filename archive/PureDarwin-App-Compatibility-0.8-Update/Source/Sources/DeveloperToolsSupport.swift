import Foundation
public import PDBundleTypes

public struct ColorResource: Hashable, @unchecked Sendable {
    public let name: String
    public let bundle: NSBundle

    public init(name: String, bundle: NSBundle) {
        self.name = name
        self.bundle = bundle
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name && lhs.bundle.isEqual(rhs.bundle) != 0
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(name)
        hasher.combine(bundle.hash)
    }
}

public struct ImageResource: Hashable, @unchecked Sendable {
    public let name: String
    public let bundle: NSBundle

    public init(name: String, bundle: NSBundle) {
        self.name = name
        self.bundle = bundle
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name && lhs.bundle.isEqual(rhs.bundle) != 0
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(name)
        hasher.combine(bundle.hash)
    }
}

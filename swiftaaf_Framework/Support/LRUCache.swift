import Foundation

public final class LRUCache<Key: Hashable, Value> {
    private final class Node {
        var key: Key?
        var value: Value?
        var next: Node?
        weak var previous: Node?
        var isEmpty = true
    }

    private let capacity: Int
    private var data: [Key: Node] = [:]
    private var head: Node

    public init(capacity: Int = 512) {
        precondition(capacity > 0, "capacity must be positive")
        self.capacity = capacity
        self.head = Node()
        head.next = head
        head.previous = head

        for _ in 0..<capacity {
            let node = Node()
            node.next = head
            node.previous = head.previous
            head.previous?.next = node
            head.previous = node
        }
    }

    public var count: Int {
        data.count
    }

    public func contains(_ key: Key) -> Bool {
        data[key] != nil
    }

    public subscript(key: Key) -> Value {
        get {
            guard let value = get(key) else {
                preconditionFailure("key not found")
            }
            return value
        }
        set {
            set(newValue, forKey: key)
        }
    }

    public func get(_ key: Key, default defaultValue: @autoclosure () -> Value? = nil) -> Value? {
        guard let node = data[key] else {
            return defaultValue()
        }
        makeFirst(node)
        head = node
        return node.value
    }

    public func set(_ value: Value, forKey key: Key) {
        if let node = data[key] {
            node.value = value
            makeFirst(node)
            head = node
            return
        }

        let node = head.previous ?? head
        if !node.isEmpty, let oldKey = node.key {
            data.removeValue(forKey: oldKey)
        }

        node.isEmpty = false
        node.key = key
        node.value = value
        head = node
        data[key] = node
    }

    public func removeValue(forKey key: Key) {
        guard let node = data.removeValue(forKey: key) else {
            return
        }

        node.isEmpty = true
        node.key = nil
        node.value = nil
        makeFirst(node)
        if let next = node.next {
            head = next
        }
    }

    private func makeFirst(_ node: Node) {
        node.previous?.next = node.next
        node.next?.previous = node.previous

        let previous = head.previous
        node.previous = previous
        node.next = previous?.next
        node.next?.previous = node
        node.previous?.next = node
    }
}

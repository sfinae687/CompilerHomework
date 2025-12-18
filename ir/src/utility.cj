package ir_structure

import std.collection.*

public class LayerdMap<K , V> where K <: Hashable & Equatable<K> {
    var layers = ArrayList<HashMap<K, V>>()

    public init() {
        layers.add(HashMap<K, V>())
    }

    func peek_layer() : HashMap<K, V> {
        layers[layers.size - 1]
    }

    public func push_layer() {
        layers.add(HashMap<K, V>())
    }

    public func pop_layer() {
        layers.remove(at: layers.size - 1)
    }

    public func add(key: K, value: V) {
        peek_layer().add(key, value)
    }
    
    public func contains(key: K) : Bool {
        for (i in (layers.size - 1) ..= 0 : -1) {
            if (layers.get(i).getOrThrow().contains(key)) {
                return true
            }
        }
        return false
    }
    public func top_contains(key: K) : Bool {
        peek_layer().contains(key)
    }
    public func top_layer() : HashMap<K, V> {
        peek_layer()
    }

    public func get(key: K) : Option<V> {
        for (i in (layers.size - 1) ..= 0 : -1) {
            let layer = layers.get(i).getOrThrow()
            if (layer.contains(key)) {
                return Some(layer.get(key).getOrThrow())
            }
        }
        return None
    }
}

public func word_cast(u: Int32) : UInt32 {
    if (u < 0) {
        return UInt32.Max - UInt32(-u) + 1
    } else {
        return UInt32(u)
    }
}

public func signed_word_cast(u: UInt32) : Int32 {
    if (u > UInt32.Max / 2) {
        return -Int32(UInt32.Max - u + 1)
    } else {
        return Int32(u)
    }
}
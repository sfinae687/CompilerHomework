package ir_structure

public abstract class TypeBase {
    public prop size : UInt64
    public prop id : String

    public operator func ==(other: TypeBase) : Bool {
        return id == other.id
    }
}

public class BasicType <: TypeBase {
    public let name : String
    public let byte_size : UInt64

    public init(name: String, byte_size: UInt64) {
        this.name = name
        this.byte_size = byte_size
    }

    public override prop size : UInt64 {
        get() {
            return this.byte_size
        }
    }

    public override prop id : String {
        get() {
            return "Basic#${name}"
        }
    }
}

public class PointerType <: TypeBase {
    public let base_type : TypeBase

    public init(base_type: TypeBase) {
        this.base_type = base_type
    }

    public override prop size : UInt64 {
        get() {
            return 8
        }
    }

    public override prop id : String {
        get() {
            return "Pointer#${base_type.id}"
        }
    }

}

public class ArraryType <: TypeBase {
    public let element_type : TypeBase
    public let length : UInt64

    public init(element_type: TypeBase, length: UInt64) {
        this.element_type = element_type
        this.length = length
    }

    public override prop size : UInt64 {
        get() {
            return this.element_type.size * this.length
        }
    }

    public override prop id : String {
        get() {
            return "Array@${element_type.id}#${length}"
        }
    }
}

class ASTContext {

}
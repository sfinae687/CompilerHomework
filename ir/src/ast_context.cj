package ir_structure

import std.collection.*

// 常量

public const word_length : UInt64 = 4

// 类型定义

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
            return word_length
        }
    }

    public override prop id : String {
        get() {
            return "Pointer#${base_type.id}"
        }
    }

}

public class ArrayType <: TypeBase {
    public let element_type : TypeBase
    public let length : UInt32

    public init(element_type: TypeBase, length: UInt32) {
        this.element_type = element_type
        this.length = length
    }

    public override prop size : UInt64 {
        get() {
            return UInt64(element_size * this.length)
        }
    }
    public prop element_size : UInt32 {
        get() {
            return UInt32(this.element_type.size)
        }
    }

    public override prop id : String {
        get() {
            return "Array@${length}#${element_type.id}"
        }
    }
}

// Builtin basic type

public let int_type = BasicType("int", word_length)
public let uint_type = BasicType("uint", word_length)
public let byte_type = BasicType("byte", 1)
public let sbyte_type = BasicType("sbyte", 1)
public let void_type = BasicType("void", 0)
public let error_type = BasicType("error", 0) // 用于标记错误的类型

public func is_signed(t: TypeBase) : Bool {
    if (t == int_type || t == sbyte_type) {
        return true
    }
    return false
}
public func is_unsigned(t: TypeBase) : Bool {
    if (t == uint_type || t == byte_type) {
        return true
    }
    return false
}
public func is_integer(t: TypeBase) : Bool {
    return is_signed(t) || is_unsigned(t)
}
public func to_signed(t: TypeBase) : TypeBase {
    if (t == uint_type) {
        return int_type
    } else if (t == byte_type) {
        return sbyte_type
    }
    return t
}
public func to_unsigned(t: TypeBase) : TypeBase {
    if (t == int_type) {
        return uint_type
    } else if (t == sbyte_type) {
        return byte_type
    }
    return t
}
public func chose_max_sized_type(t1: TypeBase, t2: TypeBase) : TypeBase {
    if (t1.size >= t2.size) {
        return t1
    }
    return t2
}

public func is_lvalue(e: ExprStmt) : Bool {
    match (e) {
        case Ref(_) => return true
        case Index(_) => return true
        case Unary(u) => 
            match (u.op) {
                case Dereference => return true
                case _ => return false
            }
        case Binary(u) =>
            match (u.op) {
                case Assign => return true
                case _ => return false
            }
        case _ => return false
    }
}

// 其他工具

// 整数类型的公共类型
public func integral_common_type(t1: TypeBase, t2: TypeBase) : TypeBase {
     if (t1 == t2) {
         return t1
     }

    if (is_signed(t1) == is_signed(t2)) {
        return chose_max_sized_type(t1, t2)
    } else {
        return to_signed(chose_max_sized_type(t1, t2))
    }
}

// 数组退化为指针类型
public func array_decay(t: TypeBase) : TypeBase {
    if (let Some(arr) <- (t as ArrayType)) {
        return PointerType(arr.element_type)
    } else {
        return t
    }
}

// 语法树标注

/* 栈帧布局
 * 
 * 初始栈寄存器指向低地址，向高地址增长
 * 配备栈顶寄存器和栈框寄存器
 * 栈顶寄存器指向下一个存放位置
 * 栈框寄存器指向当前栈帧的底部（返回地址）
 * 
 * | 参数 | 返回值地址 | 返回地址 | 上下文 2w | 变量 | 临时区和后续调用
 * 参数列表中靠后的参数位于低地址

 * 调用约定
 * 
 * 参数由调用方压入，通过一条特定的指令压入返回地址，和上下文并跳转到函数
 * 被调方构建堆栈其余部分, 弹出参数外的其他部分。
 *
*/

public const inital_local_offset = word_length * 4

public struct FrameLayout {
    public let stack_size : UInt32
    public let arg_size : UInt32

    public init(stk_sz: UInt32, arg_sz: UInt32) {
        this.stack_size = stk_sz
        this.arg_size = arg_sz
    }
}

public struct FuncAnnotation {

    // 生成器相关信息
    public let layout : FrameLayout

    public init(ly: FrameLayout) {
        this.layout = ly
    }
}

public enum AddressNote {
    | StackFrame(Int32)
    | Absolute(UInt32)
}

public class VarAnnotation {
    public var adr : ?AddressNote = None
}

public struct ExprAnnotation {
    public let expr_type : TypeBase

    public init(ty: TypeBase) {
        this.expr_type = ty
    }
}

// Note: 变量声明的类型标注内嵌在AST节点内。
// 函数和变量声明时必须立刻可知其类型，以便分析。

//  AST上下文

public class ASTContext {

    // 符号表

    public var func_annotations = HashMap<Int64, FuncAnnotation>()
    public var expr_annotations = HashMap<Int64, ExprAnnotation>()
    public var var_annotations = HashMap<Int64, VarAnnotation>()

    public var func_table = HashMap<String, FuncDecl>()
    public var global_variable = HashMap<String, VarDecl>()
    public var unamed_static = HashMap<String, VarDecl>() // 只有字符串有字面量，也只有字符串会使用这个构造
    public var expr_ref_table = HashMap<Int64, VarDecl>()


    // ID生成器
    var next_id : Int64 = 0
    var lab_id : Int64 = 0
    var unnamed_id : Int64 = 0

    public func get_id() : Int64 {
        let cur_id = next_id
        next_id += 1
        return cur_id
    }
    public func get_label() : String {
        return "L${get_id()}"
    }
    public func get_unnamed() : String {
        let name = ".unnamed${unnamed_id}"
        unnamed_id += 1
        return name
    }

    public func get_var_annotation(v: VarDecl) : ?VarAnnotation {
        let vid = v.span.node_id
        let an = var_annotations.get(vid)
        return an
    }

    public func get_expr_size(e: ExprStmt) : ?UInt64 {
        let eid = get_expr_id(e)
        let an = expr_annotations.get(eid)
        return an.flatMap({a => a.expr_type.size})
    }

    public func get_expr_ty(e: ExprStmt) : TypeBase{
        let eid = get_expr_id(e)
        let an = expr_annotations.get(eid).getOrThrow()
        return an.expr_type
    }

    public func get_layout(e: FuncDecl) : ?FrameLayout {
        let fid = e.span.node_id
        let an = func_annotations.get(fid)
        return an.flatMap({a => a.layout})
    }

}
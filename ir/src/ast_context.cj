package ir_structure

import std.collection.*

// 常量

const word_length : UInt64 = 4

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
    public let length : UInt64

    public init(element_type: TypeBase, length: UInt64) {
        this.element_type = element_type
        this.length = length
    }

    public override prop size : UInt64 {
        get() {
            return element_size * this.length
        }
    }
    public prop element_size : UInt64 {
        get() {
            return this.element_type.size
        }
    }

    public override prop id : String {
        get() {
            return "Array@${element_type.id}#${length}"
        }
    }
}

// Builtin basic type

public let int_type = BasicType("int", word_length)
public let uint_type = BasicType("uint", word_length)
public let byte_type = BasicType("byte", 1)
public let sbyte_type = BasicType("sbyte", 1)
public let void_type = BasicType("void", 0)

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
public func chose_max_sized_type(t1: TypeBase, t2: TypeBase) : TypeBase {
    if (t1.size >= t2.size) {
        return t1
    }
    return t2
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
 * | 参数 | 返回地址 | 上下文 | 变量 | 临时区和后续调用
 * 参数列表中靠后的参数位于低地址

 * 调用约定
 * 
 * 参数由调用方压入，通过一条特定的指令压入返回地址，和上下文并跳转到函数
 * 被调方构建堆栈其余部分, 弹出参数外的其他部分。
 *
*/

public struct FrameLayout {
    public let stack_size : UInt64
    public let arg_size : UInt64

    // 给定变量名/参数名到栈帧中偏移量的映射
    public let var_offset : HashMap<Int64, Int64>

    public init(stk_sz: UInt64, arg_sz: UInt64, vars: HashMap<Int64, Int64>) {
        this.stack_size = stk_sz
        this.arg_size = arg_sz
        this.var_offset = vars
    }
}

public struct FuncAnnotation {

    // 类型标注
    public let ret_type : TypeBase
    public let param_type : Array<TypeBase>

    // 生成器相关信息
    public let layout : FrameLayout

    public init(ret: TypeBase, param: Array<TypeBase>, ly: FrameLayout) {
        this.ret_type = ret
        this.param_type = param
        this.layout = ly
    }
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
    public var next_id : Int64 = 0

    public var func_anootations = HashMap<Int64, FuncAnnotation>()
    public var expr_annotations = HashMap<Int64, ExprAnnotation>()

    public var func_table = HashMap<String, FuncDecl>()
    public var global_variable = HashMap<String, FuncDecl>()

    public func get_id() : Int64 {
        let cur_id = next_id
        next_id += 1
        return cur_id
    }
}
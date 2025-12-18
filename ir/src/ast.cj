package ir_structure

import std.collection.*
import std.convert.*

public class Spce {
    public let lin : Int64
    public let col : Int64

    // 用于索引语法标注的索引，不存在则为-1
    // 标注信息所有于ASTContext。
    public var node_id : Int64 = -1

    public init(lin : Int64, col : Int64) {
        this.lin = lin
        this.col = col
    }
    public init(tk : token) {
        this.lin = tk.line
        this.col = tk.column
    }
}

// Top Structure

public enum Stmt {
    | Var(VarDecl)
    | Func(FuncDecl)
    | Expr(ExprStmt)
}

public class VarDecl {
    public let var_name: String
    public var initial: Option<ExprStmt>
    public let is_const : Bool
    public let is_param : Bool

    // 变量的类型标注可省略，可以进行自动推断。
    public var var_ty : ?TypeBase

    public let span: Spce

    public init(
        var_name: String, 
        initial: Option<ExprStmt>, 
        is_const: Bool, 
        span: Spce,
        var_ty!: ?TypeBase = None, 
        is_param! : Bool = false)
    {
        this.var_name = var_name
        this.initial = initial
        this.is_const = false
        this.var_ty = var_ty
        this.is_param = is_param
        this.span = span
    }
}
public class FuncDecl {
    public let name: String
    public let param : Array<ParamSpec>
    public let body : StmtBlock
    public let span : Spce

    // 类型标注
    // 函数的类型标注不可省略。
    // 函数类型的信息将在所有表达式类型推断完成前进行校验。
    public let ret_type : TypeBase

    public init(nm: String, param: Array<ParamSpec>, body: StmtBlock, ret: TypeBase, span: Spce) {
        this.name = nm
        this.param = param
        this.body = body
        this.span = span
        this.ret_type = ret
    }
}
public class ParamSpec <: ToString {
    public let name : String
    public let ty : TypeBase
    public let span : Spce 

    public var var_decl : ?VarDecl = None // 对应的变量声明，在语义分析时注入。

    public init(name : String, ty : TypeBase, sp: Spce) {
        this.name = name
        this.ty = ty
        this.span = sp
    }

    public func toString() {
        name
    }

    public func construct_var_decl() : VarDecl {
        if (var_decl.isNone()) {
            let vd = VarDecl(name, None, false, span, var_ty: ty, is_param: true)
            var_decl = vd
        }
        var_decl.getOrThrow()
    }
}

public class StmtBlock {
    public let lst: ArrayList<Stmt>
    public let span: Spce

    public init(lst:ArrayList<Stmt>, span: Spce) {
        this.lst = lst
        this.span = span
    }
}

// Expression

public enum ExprCastType {
    | UnsignedEp
    | SignedEp
    | Tr
    | ToSigned
    | ToUnsigned
}

public enum ExprStmt {
    | Binary(BinaryExpr)
    | Unary(UnaryExpr)
    | Ref(RefExpr)
    | Call(CallExpr)
    | Index(IndexExpr)
    | Member(MemberExpr)
    | NumberLiteral(NumberLiteralExpr)
    | StringLiteral(StringLiteralExpr)
    | If(IfExpr)
    | For(ForExpr)
    | While(WhileExpr)
    | Return(ReturnExpr)
    | Cast(ExprCastType, ExprStmt, Spce)
}

public func get_span(e: ExprStmt) : Spce {
    match (e) {
        case Binary(b) => b.span
        case Unary(u) => u.span
        case Ref(r) => r.span
        case Call(c) => c.span
        case Index(i) => i.span
        case Member(m) => m.span
        case NumberLiteral(n) => n.span
        case StringLiteral(s) => s.span
        case If(i) => i.span
        case For(f) => f.span
        case While(w) => w.span
        case Return(r) => r.span
        case Cast(_, ce, sp) => sp
    }
}
public func get_expr_id(e: ExprStmt) : Int64 {
    return get_span(e).node_id
}

public enum BinaryOpType {
    | Assign

    | Add
    | Sub
    | Mul
    | Div
    | Mod

    | LogicEq
    | NotEq
    | LogicAnd
    | LogicOr

    | Lt
    | Gt
    | Le
    | Ge
}
public class BinaryExpr {
    public let op : BinaryOpType;
    public var lhs : ExprStmt;
    public var rhs : ExprStmt;
    public let span : Spce;

    public init(op: BinaryOpType, lhs: ExprStmt, rhs: ExprStmt, span: Spce) {
        this.op = op;
        this.lhs = lhs;
        this.rhs = rhs;
        this.span = span;
    }

}

public enum UnaryOpType {
    | Postive
    | Negative
    | LogicNot
    | Dereference
    | AddressOf
}
public class UnaryExpr {
        public let op : UnaryOpType;
        public let operand : ExprStmt;
        public let span : Spce

        public init(op: UnaryOpType, operand: ExprStmt, span: Spce) {
            this.op = op
            this.operand = operand
            this.span = span
        }
}
public class StringLiteralExpr {
    public let val : String
    public let span : Spce

    public init(val: String, span: Spce) {
        this.val = val
        this.span = span
    }
}

public class NumberLiteralExpr {
    public let num_str : String
    public let span : Spce

    public init(num_str: String, span: Spce) {
        this.num_str = num_str
        this.span = span
    }

    public func toInt() : Int64 {
        return Int64.parse(num_str)
    }
    public func toUint() : UInt64 {
        return UInt64.parse(num_str)
    }
}

public class RefExpr {
    public let name : String
    public let span : Spce

    public init(name: String, span: Spce) {
        this.name = name
        this.span = span
    }
}

public class CallExpr {
    public let name : ExprStmt
    public let arg : Array<ExprStmt>
    public let span : Spce
    public init(name: ExprStmt, arg: Array<ExprStmt>, span: Spce) {
        this.name = name
        this.arg = arg  
        this.span = span
    }
}

public class IndexExpr {
    public let be : ExprStmt
    public let index : ExprStmt
    public let span : Spce

    public init(be: ExprStmt, index: ExprStmt, span: Spce) {
        this.be = be
        this.index = index
        this.span = span
    }
}

public class MemberExpr {
    public let be : ExprStmt
    public let member_name : String
    public let span : Spce

    public init(be: ExprStmt, member_name: String, span: Spce) {
        this.be = be
        this.member_name = member_name
        this.span = span
    }
}


public class IfExpr {
    public let span : Spce
    public let cond : ExprStmt
    public let body : StmtBlock
    public let else_body : ?StmtBlock

    public init(cond: ExprStmt, body: StmtBlock, else_body: ?StmtBlock, span: Spce) {
        this.cond = cond
        this.body = body
        this.else_body = else_body
        this.span = span
    }
}
public class ForExpr {
    public let var_name : String
    public var var_decl : ? VarDecl = None
    public let rg : ExprStmt
    public let body : StmtBlock
    public let span : Spce

    public init(var_name: String, rg: ExprStmt, body: StmtBlock, span: Spce) {
        this.var_name = var_name
        this.rg = rg
        this.body = body
        this.span = span
    }
}

public class WhileExpr {
    public var cond : ExprStmt
    public let body : StmtBlock
    public let span : Spce

    public init(cond: ExprStmt, body: StmtBlock, span: Spce) {
        this.cond = cond
        this.body = body
        this.span = span
    }
}

public class ReturnExpr {
    public var val : ?ExprStmt
    public var span : Spce

    public init(val: ?ExprStmt, span: Spce) {
        this.val = val
        this.span = span
    }
}
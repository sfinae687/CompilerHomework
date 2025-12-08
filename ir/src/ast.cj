package ir_structure

import std.collection.*
import std.convert.*

public struct Spce {
    public let lin : Int64
    public let col : Int64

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
    public let initial: Option<ExprStmt>
    public let is_const: Bool

    public let span: Spce

    public init(var_name: String, initial: Option<ExprStmt>, is_const: Bool, span: Spce) {
        this.var_name = var_name
        this.initial = initial
        this.is_const = is_const
        this.span = span
    }
}
public class FuncDecl {
    public let name: String
    public let param : Array<ParamSpec>
    public let body : StmtBlock
    public let span : Spce

    public init(nm: String, param: Array<ParamSpec>, body: StmtBlock, span: Spce) {
        this.name = nm
        this.param = param
        this.body = body
        this.span = span
    }
}
public struct ParamSpec <: ToString {
    public let name : String

    public init(name : String) {
        this.name = name
    }

    public func toString() {
        name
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
    public let lhs : ExprStmt;
    public let rhs : ExprStmt;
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
    public let cond : ExprStmt
    public let body : StmtBlock
    public let span : Spce

    public init(cond: ExprStmt, body: StmtBlock, span: Spce) {
        this.cond = cond
        this.body = body
        this.span = span
    }
}

// TODO: 类型系统

public struct type_info {
    public let name : String
    public let length : Int64

    public init(name : String, length : Int64) {
        this.name = name
        this.length = length
    }
}

public class ast_context {
    let type_pool = HashMap<String, type_info>()

    var stmt_list = ArrayList<Stmt>()

    // 内建类型引用
}

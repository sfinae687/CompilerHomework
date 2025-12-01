package ir_structure

import std.collection.*
import std.env.*
import std.io.*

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
    | Literal(LiteralExpr)
    | If(IfExpr)
    | For(ForExpr)
    | While(WhileExpr)
}

public enum BinaryOpType {
    | Add
    | Sub
    | Mul
    | Div
    | Mod
    | Assign
    | LogicEq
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
public class LiteralExpr {
    public let val : String
    public let span : Spce

    public init(val: String, span: Spce) {
        this.val = val
        this.span = span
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
    public let name : String
    public let arg : Array<ExprStmt>
    public let span : Spce
    public init(name: String, arg: Array<ExprStmt>, span: Spce) {
        this.name = name
        this.arg = arg  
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

// 辅助操作

struct ast_format_context {
    var indent_ct : Int64 = 0
    var out : StringWriter<OutputStream>

    public init(out: OutputStream) {
        this.out = StringWriter(out)
    }

    func new_layer() {
        var nf = this
        nf.indent_ct += 1
        return nf
    }

    func output(txt: String) {
        for (_ in 0..indent_ct) {
            out.write('\t')
        }
        out.writeln(txt)
        out.flush()
    }
}

public func dump_ast(e: Iterable<Stmt>, out: OutputStream) {
    let cxt = ast_format_context(out);

    for (ei in e) {
        do_dump_ast(ei, cxt)
    }
}

func do_dump_ast(e: StmtBlock, f: ast_format_context) : Unit {
    for (es in e.lst) {
        do_dump_ast(es, f)
    }
}

func do_dump_ast(e: Stmt, f: ast_format_context) {
    match (e) {
        case Var(v) => do_dump_ast(v, f)
        case Func(v) => do_dump_ast(v, f)
        case Expr(v) => do_dump_ast(v, f)
    }
}
func do_dump_ast(e: VarDecl, f: ast_format_context) {
    let i = e.initial
    if (let Some(ei) <- i) {
        f.output("var {${e.var_name}} =")
        do_dump_ast(ei, f.new_layer())
    } else {
        f.output("var {${e.var_name}}")
    }
}
func do_dump_ast(e: FuncDecl, f: ast_format_context) {
    f.output("function {${e.name}}")
    let nf = f.new_layer()

    for (ep in e.param) {
        nf.output("param {${ep}}")
    }
    nf.output("")

    nf.output("begin body")
    do_dump_ast(e.body, nf.new_layer())
    nf.output("end body")

    f.output("end function")
}
func do_dump_ast(e: ExprStmt, f: ast_format_context) : Unit {
    match (e) {
        case Binary(v) => do_dump_ast(v, f)
        case Unary(v) => do_dump_ast(v, f)
        case If(v) => do_dump_ast(v, f)
        case For(v) => do_dump_ast(v, f)
        case While(v) => do_dump_ast(v, f)
        case Ref(v) => do_dump_ast(v, f)
        case Call(v) => do_dump_ast(v, f)
        case Literal(v) => do_dump_ast(v, f)
    }
}
func do_dump_ast(e: BinaryExpr, f: ast_format_context) {
    let prefix = match (e.op) {
        case Add => "Add"
        case Sub => "Sub"
        case Mul => "Mul"
        case Div => "Div"
        case Mod => "Mod"
        case Assign => "Assign"
        case LogicEq => "LogicEq"
    }
    f.output("BEGIN ${prefix}")
    do_dump_ast(e.lhs, f.new_layer())
    do_dump_ast(e.rhs, f.new_layer())
    f.output("END")
}

func do_dump_ast(e: UnaryExpr, f: ast_format_context) {
    let prefix = match (e.op) {
        case Postive => "REF"
        case Negative => "NEG"
    }

    f.output("BEGIN ${prefix}")
    do_dump_ast(e.operand, f.new_layer())
    f.output("END")
}
func do_dump_ast(e: RefExpr, f: ast_format_context) {
    f.output("REF{${e.name}}")
}
func do_dump_ast(e: CallExpr, f: ast_format_context) {
    f.output("BEGIN call {${e.name}}")
    let nf = f.new_layer()

    for (pi in e.arg) {
        nf.output("begin argument")
        do_dump_ast(pi, nf.new_layer())
        nf.output("end argument\n")
    }

    f.output("END call")
}
func do_dump_ast(e: IfExpr, f: ast_format_context) {
    f.output("BEGIN IF")
    do_dump_ast(e.cond, f.new_layer())

    let nf = f.new_layer()
    nf.output("begin body")
    do_dump_ast(e.body, nf.new_layer())
    nf.output("end body")
    if (let Some(v) <- e.else_body) {
        f.output("BEGIN ELSE")
        do_dump_ast(v, f.new_layer())
        f.output("END ELSE")
    }
    f.output("END IF")

}
func do_dump_ast(e: ForExpr, f: ast_format_context) {
    f.output("BEGIN FOR {${e.var_name}}")
    do_dump_ast(e.rg, f.new_layer())

    let nf = f.new_layer()
    nf.output("begin body")
    do_dump_ast(e.body, nf.new_layer())
    nf.output("end body")

    f.output("END FOR")
}
func do_dump_ast(e: WhileExpr, f: ast_format_context) {
    f.output("BEGIN WHILE")
    do_dump_ast(e.cond, f.new_layer())

    let nf = f.new_layer()
    nf.output("begin body")
    do_dump_ast(e.body, nf.new_layer())
    nf.output("end body")

    f.output("END WHILE")
}
func do_dump_ast(e: LiteralExpr, f: ast_format_context) {
    f.output("${e.val}")
}
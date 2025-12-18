package ir_structure

import std.io.*

struct ast_format_context {
    var indent_ct : Int64 = 0
    var out : StringWriter<OutputStream>
    let ctx : ?ASTContext 

    public init(out: OutputStream, ctx!: ?ASTContext = None) {
        this.out = StringWriter(out)
        this.ctx = ctx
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

public func dump_ast(e: Iterable<Stmt>, out: OutputStream, context!: ?ASTContext = None) {
    let cxt = ast_format_context(out, ctx: context);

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

    if (let Some(ctx) <- f.ctx) {
        let vid = e.span.node_id
        if (let Some(an) <- ctx.var_annotations.get(vid)) {
            let lay = match (an.adr) {
                case Some(StackFrame(off)) => "StackFrame Offset ${off}"
                case Some(Absolute(addr)) => "Absolute Address ${addr}"
                case _ => "No Address Info"
            }
            f.output("VAR ANNOTATION :: ADDR {${lay}}")
        }
    }

    let i = e.initial
    let output = StringBuilder()
    output.append("var {${e.var_name} ")
    if (let Some(v) <- e.var_ty) {
        output.append(":: ${v.id} ")
    }
    output.append("}")
    if (let Some(ie) <- i) {
        output.append(" =")
        f.output(output.toString())
        do_dump_ast(ie, f.new_layer())
    } else {
        f.output(output.toString())
    }
}
func do_dump_ast(e: FuncDecl, f: ast_format_context) {
    f.output("function {${e.name} :: ${e.ret_type.id}}")
    let nf = f.new_layer()

    for (ep in e.param) {
        nf.output("param {${ep} :: ${ep.ty.id}}")
    }
    nf.output("")

    nf.output("begin body")
    do_dump_ast(e.body, nf.new_layer())
    nf.output("end body")

    f.output("end function")
}
func do_dump_ast(e: ExprStmt, f: ast_format_context) : Unit {
    if (let Some(ctx) <- f.ctx) {
        let eid = get_expr_id(e)
        if (let Some(an) <- ctx.expr_annotations.get(eid)) {
            let ty = an.expr_type
            f.output("EXPR :: Type {${ty.id}}")
        }
        if (let Some(ra) <- ctx.expr_ref_table.get(eid)) {
            f.output("EXPR :: ReferenceTo {${ra.var_name}}")
        }
    }

    match (e) {
        case Binary(v) => do_dump_ast(v, f)
        case Unary(v) => do_dump_ast(v, f)
        case If(v) => do_dump_ast(v, f)
        case For(v) => do_dump_ast(v, f)
        case While(v) => do_dump_ast(v, f)
        case Ref(v) => do_dump_ast(v, f)
        case Call(v) => do_dump_ast(v, f)
        case NumberLiteral(v) => do_dump_ast(v, f)
        case StringLiteral(v) => do_dump_ast(v, f)
        case Index(v) => do_dump_ast(v, f)
        case Member(v) => do_dump_ast(v, f)
        case Return(v) => do_dump_ast(v, f)
        case Cast(ty, v, sp) => do_dump_ast(ty, v, f)
    }
}

func do_dump_ast(e: ReturnExpr, f: ast_format_context) {
    f.output("RETURN")
    if (let Some(rv) <- e.val) {
        do_dump_ast(rv, f.new_layer())
    }
}

func do_dump_ast(ty: ExprCastType, e: ExprStmt, f: ast_format_context) {
    let str = match (ty) {
        case UnsignedEp => "UnsignedEp"
        case SignedEp => "SignedEp"
        case Tr => "Tr"
        case ToUnsigned => "ToUnsigned"
        case ToSigned => "ToSigned"
    }
    f.output("Cast ${str}")
    do_dump_ast(e, f.new_layer())
    f.output("Case End")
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
        case NotEq => "NotEq"
        case LogicAnd => "LogicAnd"
        case LogicOr => "LogicOr"
        case Lt => "Lt"
        case Gt => "Gt"
        case Le => "Le"
        case Ge => "Ge"
    }
    f.output("BEGIN ${prefix}")
    do_dump_ast(e.lhs, f.new_layer())
    do_dump_ast(e.rhs, f.new_layer())
    f.output("END")
}

func do_dump_ast(e: UnaryExpr, f: ast_format_context) {
    let prefix = match (e.op) {
        case Postive => "POS"
        case Negative => "NEG"
        case LogicNot => "LOGIC NOT"
        case Dereference => "DEREF"
        case AddressOf => "ADDR OF"
    }

    f.output("BEGIN ${prefix}")
    do_dump_ast(e.operand, f.new_layer())
    f.output("END")
}
func do_dump_ast(e: RefExpr, f: ast_format_context) {
    f.output("REF{${e.name}}")
}
func do_dump_ast(e: CallExpr, f: ast_format_context) {
    f.output("BEGIN call")
    f.output("FUNCTION REF")
    do_dump_ast(e.name, f.new_layer())
    f.output("END FUNCTION")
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
func do_dump_ast(e: NumberLiteralExpr, f: ast_format_context) {
    f.output("${e.num_str}")
}
func do_dump_ast(e: StringLiteralExpr, f: ast_format_context) {
    f.output("STR `${e.val}`")
}
func do_dump_ast(e: IndexExpr, f: ast_format_context) {
    f.output("BEGIN INDEX")
    do_dump_ast(e.be, f.new_layer())
    do_dump_ast(e.index, f.new_layer())
    f.output("END INDEX")
}
func do_dump_ast(e: MemberExpr, f: ast_format_context) {
    f.output("BEGIN MEMBER {${e.member_name}}")
    do_dump_ast(e.be, f.new_layer())
    f.output("END MEMBER")
}
package Parser

import ir_structure.*
import std.collection.*

const InGlobal = 0
const InFunction = 1
const InExpr = 2
const InVar = 3

// 语法树的语意分析转换器
public class AnnotatedParser {
    let log : Bool
    var error_ct : Int64 = 0

    var ctx = ASTContext()
    var sen = ArrayStack<Int>()
    var stmt_lists = ArrayList<Stmt>()

    var variable_table = LayerdMap<String, VarDecl>()

    var global_offset : UInt32 = 2 // 0 和 1 留给了内存映射端口
    var local_offset = Int32(inital_local_offset)
    var max_variable_area_size = UInt32(0)
    var local_offset_stk = ArrayStack<Int32>()

    var current_function : ?FuncDecl = None

    public init(log! : Bool = true) {
        this.log = log
    }

    func senerio() : Int {
        sen.peek().getOrThrow()
    }

    func panic_annotate(msg: String, spce: Spce) {
        if (log) {
            println("Error at ${spce.lin}:${spce.col}: ${msg}")
        }
        error_ct += 1
    }

    public prop error_count : Int64 {
        get() {
            error_ct
        }
    }

    func mark_func_as_error(f: FuncDecl) {
        ctx.func_table.remove(f.name)
    }

    func new_local() {
        if (local_offset_stk.isEmpty()) {
            max_variable_area_size = 0
        }
        local_offset_stk.add(local_offset)
    }
    func pop_local() {
        max_variable_area_size = max(max_variable_area_size, UInt32(local_offset)-UInt32(inital_local_offset))
        local_offset = local_offset_stk.remove().getOrThrow()
    }

    
    // 混合编译单元并更新全局符合表
    public func add_unit(u: ArrayList<Stmt>) {
        for (stmt in u) {
            match (stmt) {
                case Var(v) => 
                    let gt = ctx.global_variable
                    if (gt.contains(v.var_name)) {
                        panic_annotate("Global variable '${v.var_name}' is already defined.", v.span)
                    } else if (let None <- v.var_ty) {
                        panic_annotate("Global variable '${v.var_name}' must have type annotation.", v.span)
                    } else {
                        gt.add(v.var_name, v)
                    }
                case Func(f) => 
                    let ft = ctx.func_table
                    if (ft.contains(f.name)) {
                        panic_annotate("Function '${f.name}' is already defined.", f.span)
                    } else {
                        ft.add(f.name, f)
                    }
                case Expr(e) =>
                    panic_annotate("Expression statements are not allowed in global scope.", get_span(e))
                    return 
            }
            stmt_lists.add(stmt)
        }
    }

    public func clear() {
        stmt_lists.clear()
    }

    public func annotate() : ASTContext {
        sen.add(InGlobal)
        for (gv in ctx.global_variable.values()) {
            variable_table.add(gv.var_name, gv)
        }


        for (stmt in stmt_lists) {
            annotate_stmt(stmt)
        }

        variable_table.pop_layer()
        sen.remove()
        ctx
    }

    public func annotate_stmt(s: Stmt) : Unit{
        match (s) {
            case Var(v) => annotate_var(v)
            case Func(f) => annotate_func(f)
            case Expr(e) => annotate_expr(e)
        }
    }

    public func annotate_var(v: VarDecl) {
        let cur_sen = senerio()
        sen.add(InVar)

        // 类型推导Mini
        if (v.var_ty.isNone() && v.initial.isNone()) {
            panic_annotate("Variable declaration must have type annotation or initializer.", v.span)
        } else if (v.var_ty.isNone()) {
            let (nv, id) = annotate_expr(v.initial.getOrThrow())
            v.initial = nv
            v.var_ty = ctx.expr_annotations.get(id).map({ea=> ea.expr_type})
            if (v.var_ty.isNone() || v.var_ty.getOrThrow() == error_type) {
                panic_annotate("Cannot infer type for variable '${v.var_name}'.", v.span)
                v.var_ty = error_type
            }
        } else if (v.initial.isSome()) {
            let (nv, id) = annotate_expr(v.initial.getOrThrow())
            let (nv2, id2) = try_cast(nv, v.var_ty.getOrThrow())
            v.initial = nv2
        }

        // 全局变量的处理
        if (cur_sen == InGlobal) {
            let cid = ctx.get_id()
            v.span.node_id = cid
            let var_an = VarAnnotation()
            let vty = v.var_ty.getOrThrow()
            let blk_sz = vty.size
            if (vty == error_type) {
                panic_annotate("Variable '${v.var_name}' has invalid type annotation.", v.span)
            }

            var_an.adr = AddressNote.Absolute(global_offset)

            global_offset += UInt32(blk_sz)
            ctx.var_annotations.add(cid, var_an)

        } else if (cur_sen == InFunction) {
            if (variable_table.top_contains(v.var_name)) {
                panic_annotate("Variable name '${v.var_name}' is already defined in current scope.", v.span)
                return
            }

            let cid = ctx.get_id()
            v.span.node_id = cid
            let var_an = VarAnnotation()
            let vty = v.var_ty.getOrThrow()
            let vsz = vty.size
            var_an.adr = AddressNote.StackFrame(local_offset)
            local_offset += Int32(vsz)

            ctx.var_annotations.add(cid, var_an)
            variable_table.add(v.var_name, v)
        } else {
            panic_annotate("Unexpected context for variable declaration of ${v.var_name}", v.span)
            return
        }

        sen.remove()
        return
    }
    public func annotate_func(f: FuncDecl) {
        if (senerio() != InGlobal) {
            panic_annotate("Function declaration is only allowed in global scope.", f.span)
            return
        }

        sen.add(InFunction)
        variable_table.push_layer()
        current_function = f

        var param_offset : Int32= 0
        for (pm in f.param) {
            if (variable_table.top_contains(pm.name)) {
                panic_annotate("Parameter name '${pm.name}' is already defined in function '${f.name}'.", pm.span)
                continue
            }

            let vd = pm.construct_var_decl()
            let cid = ctx.get_id()
            let van = VarAnnotation()
            let vty = pm.ty

            let vsz = Int32(if (vty is ArrayType) {
                word_length
            } else {
                vty.size
            })

            param_offset -= vsz
            van.adr = AddressNote.StackFrame(param_offset)
            vd.span.node_id = cid

            variable_table.add(pm.name, vd)
            ctx.var_annotations.add(cid, van)
        }

        let rt_ty = f.ret_type
        if (rt_ty == error_type) {
            panic_annotate("Function '${f.name}' has invalid return type annotation.", f.span)
        } else if (rt_ty is ArrayType) {
            panic_annotate("Function '${f.name}' cannot have array return type.", f.span)
        }
        
        annotate_block(f.body)

        let vsz = max_variable_area_size
        let layout = FrameLayout(vsz, UInt32(-param_offset))
        let fa = FuncAnnotation(layout)
        let cid = ctx.get_id()
        f.span.node_id = cid
        ctx.func_annotations.add(cid, fa)

        current_function = None
        variable_table.pop_layer()
        sen.remove()
        return
    }

    func annotate_block(e: StmtBlock) {
        variable_table.push_layer()
        new_local()

        for (stmt in e.lst) {
            annotate_stmt(stmt)
            if (let Expr(Return(_)) <- stmt) {
                break
            }
        }

        pop_local()
        variable_table.pop_layer()
    }

    func annotate_expr(e: ExprStmt) : (ExprStmt, Int64) {
        match(e) {
            case Binary(v) => return annotate_expr(v)
            case Unary(v) => return annotate_expr(v)
            case Ref(v) => return annotate_expr(v)
            case Call(v) => return annotate_expr(v)
            case Index(v) => return annotate_expr(v)
            case NumberLiteral(v) => return annotate_expr(v)
            case StringLiteral(v) => return annotate_expr(v)
            case If(v) => return annotate_expr(v)
            case For(v) => return annotate_expr(v)
            case While(v) => return annotate_expr(v)
            case Return(v) => return annotate_expr(v)
            case _ => 
                panic_annotate("Unannotable expression type.", get_span(e))
                return (e, -1)
        }
    }

    func annotate_expr(e: UnaryExpr) : (ExprStmt, Int64) {
        let (chd, chd_id) = annotate_expr(e.operand)
        if (chd_id == -1) {
            return (Unary(e), -1)
        }
        let chd_an = ctx.expr_annotations.get(chd_id).getOrThrow()
        let chd_ty = chd_an.expr_type

        let cid = ctx.get_id()
        e.span.node_id = cid
        match (e.op) {
            case Postive | Negative | LogicNot =>
                if (!is_integer(chd_ty)) {
                    panic_annotate("Unary Operator + or - requires integer operand.", e.span)
                    return (Unary(e), -1)
                }
                let res_ty = if (let LogicNot <- e.op) {
                    byte_type
                } else {
                    chd_ty
                }
                let ea = ExprAnnotation(res_ty)
                ctx.expr_annotations.add(cid, ea)
            case AddressOf => 
                if (!is_lvalue(chd)) {
                    panic_annotate("Operand of address-of operator must be an lvalue.", e.span)
                    return (Unary(e), -1)
                }
                let res_ty = PointerType(chd_ty)
                let ea = ExprAnnotation(res_ty)
                ctx.expr_annotations.add(cid, ea)
            case Dereference =>
                if (let Some(pt) <- (chd_ty as PointerType)) {
                    let res_ty = pt.base_type
                    let ea = ExprAnnotation(res_ty)
                    ctx.expr_annotations.add(cid, ea)
                } else {
                    panic_annotate("Operand of dereference operator must be a pointer type.", e.span)
                    return (Unary(e), -1)
                }
        }
        
        return (Unary(e), cid)
    }

    func annotate_expr(e: BinaryExpr) : (ExprStmt, Int64) {
        let (lhs, lhs_id) = annotate_expr(e.lhs)
        let (rhs, rhs_id) = annotate_expr(e.rhs)
        if (lhs_id == -1 || rhs_id == -1) {
            return (Binary(e), -1)
        }
        let lhs_an = ctx.expr_annotations.get(lhs_id).getOrThrow()
        let rhs_an = ctx.expr_annotations.get(rhs_id).getOrThrow()
        let lhs_ty = lhs_an.expr_type
        let rhs_ty = rhs_an.expr_type

        let cid = ctx.get_id()
        e.span.node_id = cid

        func arithmetical_expr() : (ExprStmt, Int64) {
            if (! (is_integer(lhs_ty) && is_integer(rhs_ty))) {
                panic_annotate("Operands must be both integers for arithmetical binary operators.", e.span)
                return (Binary(e), -1)
            }

            let common_ty = integral_common_type(lhs_ty, rhs_ty)
            let (nlhs, nlhs_id) = try_cast(lhs, common_ty)
            let (nrhs, nrhs_id) = try_cast(rhs, common_ty)
            if (nlhs_id == -1 || nrhs_id == -1) {
                return (Binary(e), -1)
            }
            e.lhs = nlhs
            e.rhs = nrhs
            
            let ea = ExprAnnotation(common_ty)
            ctx.expr_annotations.add(cid, ea)
            return (Binary(e), cid)
        }

        match (e.op) {
            case Assign =>
                if (! is_lvalue(lhs)) {
                    panic_annotate("Left-hand side of assignment must be an lvalue.", e.span)
                    return (Binary(e), -1)
                }

                let (nrhs, nrhid) = try_cast(rhs, lhs_ty)
                if (nrhid == -1) {
                    return (Binary(e), -1)
                }
                e.rhs = nrhs

                let ean = ExprAnnotation(void_type)
                ctx.expr_annotations.add(cid, ean)

            case Add | Sub =>
                if (lhs_ty is PointerType || rhs_ty is PointerType) {
                    let any_int = is_integer(lhs_ty) || is_integer(rhs_ty)
                    let both_ptr = (lhs_ty is PointerType) && (rhs_ty is PointerType)
                    if (let Add <- e.op && !any_int) {
                        panic_annotate("One operand of + must be an integer when the other is a pointer.", e.span)
                        return (Binary(e), -1)
                    } else if (let Sub <- e.op && !(both_ptr || any_int)) {
                        panic_annotate("Operands of - must be both pointers or one pointer and one integer.", e.span)
                        return (Binary(e), -1)
                    }

                    if (let Sub <- e.op && both_ptr) {
                        let lpt = (lhs_ty as PointerType).getOrThrow()
                        let rpt = (rhs_ty as PointerType).getOrThrow()
                        if (! (lpt.base_type == rpt.base_type)) {
                            panic_annotate("Pointer substruct must on same base type", e.span)
                            return (Binary(e), -1)
                        }
                        let res_ty = int_type
                        let ea = ExprAnnotation(res_ty)
                        ctx.expr_annotations.add(cid, ea)
                    } else {
                        let ptr_e : ExprStmt
                        let int_e : ExprStmt
                        let ptr_ty : PointerType
                        if (lhs_ty is PointerType) {
                            ptr_e = lhs
                            int_e = rhs
                            ptr_ty = (lhs_ty as PointerType).getOrThrow()
                        } else {
                            ptr_e = rhs
                            int_e = lhs
                            ptr_ty = (rhs_ty as PointerType).getOrThrow()
                        }

                        let ele_sz = ptr_ty.base_type.size
                        let (nint_e, nint_id) = try_cast(int_e, int_type)
                        let factor_expr = NumberLiteral(NumberLiteralExpr("${ele_sz}", Spce(-1, -1)))
                        let (int_e2, int_id2) = annotate_expr(BinaryExpr(Mul, nint_e, factor_expr, Spce(-1, -1)))

                        e.lhs = ptr_e
                        e.rhs = int_e2

                        let ea = ExprAnnotation(ptr_ty)
                        ctx.expr_annotations.add(cid, ea)
                    }

                } else if (is_integer(lhs_ty) && is_integer(rhs_ty)) {
                    return arithmetical_expr()
                } else {
                    panic_annotate("Operands of + or - must be integers or pointers.", e.span)
                    return (Binary(e), -1)
                }


            case Mul | Div | Mod =>
                return arithmetical_expr()
            case LogicEq | NotEq | LogicAnd | LogicOr | Lt | Gt | Le | Ge =>
                if (! (is_integer(lhs_ty) && is_integer(rhs_ty))) {
                    panic_annotate("Operands must be both integers for logical binary operators.", e.span)
                    return (Binary(e), -1)
                }

                let common_ty = integral_common_type(lhs_ty, rhs_ty)
                let (nlhs, nlhs_id) = try_cast(lhs, common_ty)
                let (nrhs, nrhs_id) = try_cast(rhs, common_ty)
                if (nlhs_id == -1 || nrhs_id == -1) {
                    return (Binary(e), -1)
                }
                e.lhs = nlhs
                e.rhs = nrhs

                let res_ty = byte_type
                let ea = ExprAnnotation(res_ty)
                ctx.expr_annotations.add(cid, ea)
        }
        return (Binary(e), cid)
    }

    func annotate_expr(e: RefExpr) : (ExprStmt, Int64) {
        if (! variable_table.contains(e.name)) {
            panic_annotate("Variable '${e.name}' is not defined.", e.span)
            return (Ref(e), -1)
        }

        let vd = variable_table.get(e.name).getOrThrow()
        let cid = ctx.get_id()
        e.span.node_id = cid
        let rty = vd.var_ty.getOrThrow()
        let ea = if (let Some(aty) <- (rty as ArrayType)) {
            ExprAnnotation(PointerType(aty.element_type))
        } else {
            ExprAnnotation(rty)
        }
        ctx.expr_annotations.add(cid, ea)
        ctx.expr_ref_table.add(cid, vd)
        return (Ref(e), cid)
    }

    func annotate_expr(e: CallExpr) : (ExprStmt, Int64) {
        let fn_name = if (let Ref(rn) <- e.name ) {
            rn.name
        } else {
            panic_annotate("Function name in call expression must be a direct reference.", e.span)
            return (Call(e), -1)
        }

        if (let Some(fd) <- ctx.func_table.get(fn_name)) {
            if (fd.param.size != e.arg.size) {
                panic_annotate("Function '${fn_name}' expects ${fd.param.size} arguments but got ${e.arg.size}.", e.span)
                return (Call(e), -1)
            }

            let arg_sz = e.arg.size
            for (i in 0..arg_sz) {
                let p = fd.param[i]
                let a = e.arg[i]
                var (na, na_id) = annotate_expr(a)
                if (na_id == -1) {
                    return (Call(e), -1)
                }

                (na, na_id) = try_cast(na, p.ty)
                if (na_id == -1) {
                    return (Call(e), -1)
                }
                e.arg[i] = na

            }

            let cid = ctx.get_id()
            e.span.node_id = cid
            let ret_ty = fd.ret_type
            let ea = ExprAnnotation(ret_ty)
            ctx.expr_annotations.add(cid, ea)
            return (Call(e), cid)
        } else {
            panic_annotate("Function '${fn_name}' is not defined.", e.span)
            return (Call(e), -1)
        }
    }

    func annotate_expr(e: NumberLiteralExpr) : (ExprStmt, Int64) {
        let cid = ctx.get_id()
        e.span.node_id = cid
        let ea = ExprAnnotation(int_type)
        ctx.expr_annotations.add(cid, ea)
        return (NumberLiteral(e), cid)
    }
    func annotate_expr(e: StringLiteralExpr) : (ExprStmt, Int64) {
        let content = e.val 
        let cid = ctx.get_id()
        e.span.node_id = cid
        let vd = get_unnamed_var(content)
        let ea = ExprAnnotation(PointerType(byte_type))

        ctx.expr_annotations.add(cid, ea)
        ctx.expr_ref_table.add(cid, vd)

        return (StringLiteral(e), cid)
    }

    func annotate_expr(e: IndexExpr) : (ExprStmt, Int64) {
        let (arr_nd, arr_id) = annotate_expr(e.be)
        let (idx_nd, idx_id) = annotate_expr(e.index)
        if (arr_id == -1 || idx_id == -1) {
            return (Index(e), -1)
        }

        let arr_an = ctx.expr_annotations.get(arr_id).getOrThrow()
        let idx_an = ctx.expr_annotations.get(idx_id).getOrThrow()
        let arr_ty = arr_an.expr_type
        let idx_ty = idx_an.expr_type

        if (! is_integer(idx_ty)) {
            panic_annotate("Index expression must be of integer type.", e.span)
            return (Index(e), -1)
        }

        if (let Some(at) <- (arr_ty as PointerType)) {
            let cid = ctx.get_id()
            e.span.node_id = cid
            let ea = ExprAnnotation(at.base_type)
            ctx.expr_annotations.add(cid, ea)
            return (Index(e), cid)
        } else {
            panic_annotate("Cannot index non-pointer type.", e.span)
            return (Index(e), -1)
        }
    }

    func annotate_expr(e: IfExpr) : (ExprStmt, Int64) {
        let (cond_nd, cond_id) = annotate_expr(e.cond)
        if (cond_id == -1) {
            return (If(e), -1)
        }
        let cond_an = ctx.expr_annotations.get(cond_id).getOrThrow()
        let cond_ty = cond_an.expr_type

        if (! is_integer(cond_ty)) {
            panic_annotate("Condition expression in if statement must be of integer type.", e.span)
            return (If(e), -1)
        }

        annotate_block(e.body)
        if (let Some(else_body) <- e.else_body) {
            annotate_block(else_body)
        }

        let cid = ctx.get_id()
        e.span.node_id = cid
        let ea = ExprAnnotation(void_type) // TODO 控制流表达式的分析
        ctx.expr_annotations.add(cid, ea)
        return (If(e), cid)
    }

    func annotate_expr(e: ForExpr) : (ExprStmt, Int64) {
        let vd : VarDecl
        let ele_ty : TypeBase
        annotate_expr(e.rg)
        if (let Ref(re) <- e.rg) {
            let name = re.name
            if (! variable_table.contains(name)) {
                panic_annotate("Range variable '${name}' is not defined.", e.span)
                return (For(e), -1)
            } else {
                vd = variable_table.get(name).getOrThrow()
                let vty = vd.var_ty.getOrThrow()
                if (let Some(aty) <- (vty as ArrayType)) {
                    ele_ty = aty.element_type
                } else {
                    panic_annotate("Range variable '${name}' must be of array type.", e.span)
                    return (For(e), -1)
                }
            }
        } else {
            panic_annotate("Range expression in for-statement must be a direct reference.", e.span)
            return (For(e), -1)
        }

        // 为循环变量添加一个声明
        // 这里将其实现为指针类型，因为数组赋值在目前结构下难以实现
        // TODO 如果实现了数组赋值相关的内容，请更改这里
        let nvd = VarDecl(e.var_name, None, false, Spce(e.span.lin, e.span.col), var_ty: PointerType(ele_ty), is_param: false)
        e.var_decl = nvd
        annotate_var(nvd)

        annotate_block(e.body)
        let cid = ctx.get_id()
        e.span.node_id = cid
        let ea = ExprAnnotation(void_type) // TODO 控制流表达式的分析
        ctx.expr_annotations.add(cid, ea)
        ctx.expr_ref_table.add(cid, nvd)
        e.var_decl = nvd
        return (For(e), cid)
    }
    func annotate_expr(e: WhileExpr) : (ExprStmt, Int64) {
        let (cond_nd, cond_id) = annotate_expr(e.cond)
        if (cond_id == -1) {
            return (While(e), -1)
        }
        let cond_an = ctx.expr_annotations.get(cond_id).getOrThrow()
        let cond_ty = cond_an.expr_type
        let (ncond_nd, ncond_id) = try_cast(cond_nd, byte_type)
        e.cond = ncond_nd

        if (! is_integer(cond_ty)) {
            panic_annotate("Condition expression in while statement must be of integer type.", e.span)
            return (While(e), -1)
        }

        annotate_block(e.body)

        let cid = ctx.get_id()
        e.span.node_id = cid
        let ea = ExprAnnotation(void_type) // TODO 控制流表达式的分析
        ctx.expr_annotations.add(cid, ea)
        return (While(e), cid)
    }

    func annotate_expr(e: ReturnExpr) : (ExprStmt, Int64) {
        let cur_fn = current_function.getOrThrow()
        let cur_rt = cur_fn.ret_type

        if (cur_rt == void_type) {
            if (e.val.isSome()) {
                panic_annotate("Void function '${cur_fn.name}' cannot return a value.", e.span)
                return (Return(e), -1)
            }
        } else {
            if (e.val.isNone()) {
                panic_annotate("Non-void function '${cur_fn.name}' must return a value.", e.span)
                return (Return(e), -1)
            } else {
                let (rv, rv_id) = annotate_expr(e.val.getOrThrow())
                if (rv_id == -1) {
                    return (Return(e), -1)
                }
                let (nrv, nrv_id) = try_cast(rv, cur_rt)
                if (nrv_id == -1) {
                    return (Return(e), -1)
                }
                e.val = nrv
            }
        }

        let cid = ctx.get_id()
        e.span.node_id = cid
        let ea = ExprAnnotation(void_type)
        ctx.expr_annotations.add(cid, ea)
        return (Return(e), cid)
    }

    func try_cast(e: ExprStmt, to: TypeBase) : (ExprStmt, Int64) {
        let eid = get_expr_id(e)
        let ety = ctx.expr_annotations.get(eid).getOrThrow().expr_type
        if (ety == to) {
            return (e, eid)
        }

        if (is_integer(ety) && is_integer(to)) {
            return try_integral_cast(e, to)
        } else if (ety is PointerType && to is ArrayType) {
            return (e, eid)
        } else {
            panic_annotate("Cannot cast from type '${ety.id}' to incompatible type '${to.id}'.", get_span(e))
            return (e, -1)
        }
    }
    func try_integral_cast(e: ExprStmt, to: TypeBase) : (ExprStmt, Int64) {
        let eid = get_expr_id(e)
        let ety = ctx.expr_annotations.get(eid).getOrThrow().expr_type

        if (let NumberLiteral(iv) <- e) {
            let new_an = ExprAnnotation(to)
            ctx.expr_annotations.add(eid, new_an)
            return (e, eid)
        } else if (ety.size > to.size) {
            // 截断
            let cast_nd = Cast(Tr, e, Spce(-1, -1))
            let cid = ctx.get_id()
            get_span(cast_nd).node_id = cid
            let ea = ExprAnnotation(to)
            ctx.expr_annotations.add(cid, ea)
            return (cast_nd, cid)
        }

        if (ety == to) {
            return (e, eid)
        } else {
            let same_sz = ety.size == to.size
            let same_signed = is_signed(ety) == is_signed(to)

            var cur_nd : ExprStmt = e
            var cur_ty : TypeBase = ety
            if (! same_signed) {
                let (nxt_nd, nxt_ty) = if (is_signed(to)) {
                    (Cast(ToUnsigned, cur_nd, Spce(-1, -1)), to_unsigned(ety))
                } else {
                    (Cast(ToSigned, cur_nd, Spce(-1, -1)), to_signed(ety))
                }
                let cid = ctx.get_id()
                get_span(nxt_nd).node_id = cid
                let ea = ExprAnnotation(nxt_ty)
                ctx.expr_annotations.add(cid, ea)
                cur_nd = nxt_nd
                cur_ty = nxt_ty
            }

            if (! same_sz) {
                cur_nd = if (is_signed(cur_ty)) {
                    Cast(SignedEp, cur_nd, get_span(cur_nd))
                } else {
                    Cast(UnsignedEp, cur_nd, get_span(cur_nd))
                }
                let cid = ctx.get_id()
                get_span(cur_nd).node_id = cid
                let ea = ExprAnnotation(to)
                ctx.expr_annotations.add(cid, ea)
            }
            return (cur_nd, get_expr_id(cur_nd))
        }
    }

    func get_unnamed_var(t: String) : VarDecl {
        if (let Some(vd) <- ctx.unamed_static.get(t)) {
            return vd
        } else {
            let sz = UInt32(t.size + 1)
            let uname = ctx.get_unnamed()
            let vd = VarDecl(uname, None, true, Spce(-1, -1), var_ty: ArrayType(byte_type, sz));
            let cid = ctx.get_id()
            let van = VarAnnotation()
            van.adr = AddressNote.Absolute(global_offset)
            ctx.var_annotations.add(cid, van)

            global_offset += sz

            ctx.unamed_static.add(t, vd)
            vd.span.node_id = cid
            return vd
        }
    }

}
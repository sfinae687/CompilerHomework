package Parser

import ir_structure.*
import std.collection.*
import std.sort.*
import std.convert.*

enum GlobalDescriptor {
    | GlobalVariable(VarDecl)
    | StaticString(VarDecl, String)
}
type GlobalList = ArrayList<GlobalDescriptor>

public class CodeGenerator {
    
    let ctx : ASTContext
    var cur_fn : Option<FuncDecl> = None

    public init(c: ASTContext) {
        ctx = c
    }

    func entry_point(gd: GlobalList) : StackCodeFragment {
        var fg = StackCodeFragment()
        func get_vd(v: GlobalDescriptor) : VarDecl {
            match (v) {
                case GlobalVariable(vd) => return vd
                case StaticString(vd, s) => return vd
            }
        }
        func get_offset(v: GlobalDescriptor) : UInt32 {
            let ve = get_vd(v)
            let vid = ve.span.node_id
            let an = ctx.var_annotations.get(vid).getOrThrow()
            match (an.adr) {
                case Some(Absolute(addr)) => return addr
                case _ =>
                    throw UnexeceptedType("Global variable ${ve.var_name} does not have an absolute address assigned.")
            }
        }
        
        let sz = gd.size
        let id = ArrayList<Int>(sz, {i=>i})
        let offset = ArrayList<UInt32>(sz, {
            i => get_offset(gd[i])
        })

        sort<Int>(id, lessThan: {a, b => offset[a] < offset[b] })

        var global_off : UInt32 = 2
        for (i in 0..sz) {
            let idx = id[i]
            let cur_off = offset[idx]
            let gld = gd[idx]
            let vd = get_vd(gld)
            let vsz = vd.var_ty.getOrThrow().size

            if (cur_off < global_off) {
                throw UnexeceptedType("Global variable ${vd.var_name} has overlapping address at ${cur_off}.")
            }
            match (gld) {
                case GlobalVariable(_) =>
                    if (cur_off > global_off) {
                        let gap = cur_off - global_off
                        fg.add_instruction(bounded_stack_expand(UInt32(gap)))
                    }
                    fg.add_instruction([
                        bounded_stack_expand(UInt32(vsz))
                    ])

                    if (let Some(init_expr) <- vd.initial) {
                        fg.add_instruction([
                            loadiw(cur_off)
                        ])

                        if (let Some(init_expr) <- vd.initial) {
                            fg.append(value_decay(init_expr))
                        }

                        fg.add_instruction([
                            indirect_store(var_inst_sz(vd))
                        ])
                    }
                    
                    global_off = cur_off + UInt32(vsz)
                case StaticString(_, s) =>
                    if (cur_off > global_off) {
                        let gap = cur_off - global_off
                        fg.add_instruction(bounded_stack_expand(UInt32(gap)))
                    }
                    for (ch in s) {
                        fg.add_instruction([
                            loadi(ch)
                        ])
                        global_off += 1
                    }
                    // Null terminator
                    fg.add_instruction([
                        loadi(UInt8(0))
                    ])
                    global_off += 1
            }
        }
        fg
    }

    public func generate() : StackCodeFragment {
        let global_vars = GlobalList()
        for (v in ctx.global_variable.values()) {
            global_vars.add(GlobalVariable(v))
        }
        for ((k, v) in ctx.unamed_static) {
            global_vars.add(StaticString(v, k))
        }

        let fg = StackCodeFragment()
        fg.append(entry_point(global_vars))
        
        fg.append(generate_call([], instruction_address.label("main")))
        fg.add_instruction([halt])

        for (fn in ctx.func_table.values()) {
            fg.append(generate(fn))
        }

        return fg
    }

    func generate(e: FuncDecl) : StackCodeFragment {
        let fg = StackCodeFragment()
        let layout = ctx.get_layout(e).getOrThrow()
        let fn_name = e.name
        cur_fn = e

        fg.add_instruction([
            label(fn_name),
            stack_expand(layout.stack_size)
        ])

        fg.append(generate(e.body))

        fg.add_instruction([panic])

        fg
    }
    func generate(e: StmtBlock) : StackCodeFragment {
        let fg = StackCodeFragment()
        for (st in e.lst) {
            fg.append(generate(st, expr_no_keep: true))
        }
        fg
    }

    func generate(e: Stmt, expr_no_keep!: Bool = false) : StackCodeFragment {
        match (e) {
            case Var(v) => return generate(v)
            case Func(v) => return generate(v)
            case Expr(v) => 
                let fg = generate(v)
                if (expr_no_keep) {
                    let ty = ctx.get_expr_ty(v)
                    let sz = ty.size
                    if (sz > 0) {
                        fg.add_instruction([
                            stack_shrink(UInt32(sz))
                        ])
                    }
                }
                return fg
        }
    }

    func generate(e: VarDecl) : StackCodeFragment {
        let fg = StackCodeFragment()

        if (let Some(ie) <- e.initial) {
            fg.append(get_address(e))
            fg.append(value_decay(ie))
            fg.add_instruction([
                indirect_store(var_inst_sz(e))
            ])
        } else {
            return StackCodeFragment()
        }
        fg
    }


    func generate(e: ExprStmt) : StackCodeFragment {
        match (e) {
            case Binary(v) => generate(v)
            case Unary(v) => generate(v)
            case Call(v) => generate(v)
            case Index(v) => generate(v)
            case NumberLiteral(v) => generate(v)
            case StringLiteral(v) => generate(v)
            case Ref(v) => generate(v)
            case If(v) => generate(v)
            case For(v) => generate(v)
            case While(v) => generate(v)
            case Return(v) => generate(v)
            case Cast(t, e, s) => generate_cast(t, e)
            case _ => throw UnexeceptedType("Expression type not implemented in codegen.")
        }
    }

    func generate(e: BinaryExpr) : StackCodeFragment {
        let fg = StackCodeFragment()
        match (e.op) {
            case Assign =>
                fg.append(generate(e.lhs))
                fg.append(value_decay(e.rhs))
                fg.add_instruction([
                    indirect_store(ty_inst_sz(ctx.get_expr_ty(e.lhs)))
                ])
                // TODO 
                return fg
            case _ =>
                fg.append(value_decay(e.lhs))
                fg.append(value_decay(e.rhs))
        }
        let wors_sz = ty_inst_sz(ctx.get_expr_ty(Binary(e)))
        let chd_sz = ty_inst_sz(ctx.get_expr_ty(e.lhs))
        let is_signed = is_signed(ctx.get_expr_ty(e.lhs))
        match (e.op) {
            case Add =>
                fg.add_instruction([add(wors_sz)])
            case Sub =>
                fg.add_instruction([sub(wors_sz)])
            case Mul =>
                fg.add_instruction([mult(wors_sz)])
            case Div =>
                fg.add_instruction([div(wors_sz)])
            case Mod =>
                fg.add_instruction([mod(wors_sz)])
            case LogicEq =>
                fg.add_instruction([eq(chd_sz)])
            case NotEq =>
                fg.add_instruction([neq(chd_sz)])
            case Gt =>
                if (is_signed) {
                    fg.add_instruction([StackCode.sgt(chd_sz)])
                } else {
                    fg.add_instruction([StackCode.gt(chd_sz)])
                }
            case Ge =>
                if (is_signed) {
                    fg.add_instruction([StackCode.sge(chd_sz)])
                } else {
                    fg.add_instruction([StackCode.ge(chd_sz)])
                }
            case Lt =>
                if (is_signed) {
                    fg.add_instruction([StackCode.slt(chd_sz)])
                } else {
                    fg.add_instruction([StackCode.lt(chd_sz)])
                }
            case Le =>
                if (is_signed) {
                    fg.add_instruction([StackCode.sle(chd_sz)])
                } else {
                    fg.add_instruction([StackCode.le(chd_sz)])
                }
            case LogicAnd =>
                fg.add_instruction([and(wors_sz)])
            case LogicOr =>
                fg.add_instruction([or(wors_sz)])
            case _ =>
                throw UnexeceptedType("Binary operator not implemented in codegen.")
        }
        return fg
    }

    func generate(e: UnaryExpr) : StackCodeFragment {
        let fg = StackCodeFragment()
        let word_sz = ty_inst_sz(ctx.get_expr_ty(Unary(e)))
        match (e.op) {
            case Postive => return value_decay(e.operand)
            case Negative =>
                match (word_sz) {
                    case ByteSz =>
                        fg.add_instruction([loadi(0)])
                    case WordSz =>
                        fg.add_instruction([loadiw(0)])
                }
                fg.append(value_decay(e.operand))
                fg.add_instruction([StackCode.sub(word_sz)])
                return fg
            case LogicNot =>
                fg.append(value_decay(e.operand))
                fg.add_instruction([not(word_sz)])
                return fg
            case Dereference =>
                fg.append(value_decay(e.operand))
                return fg
            case AddressOf =>
                if (! is_lvalue(e.operand)) {
                    throw UnexeceptedType("Operand of address-of operator is not an lvalue.")
                }
                fg.append(generate(e.operand))
                return fg
        }
    }

    func generate(e: CallExpr) : StackCodeFragment {
        let fn_name = if (let Ref(v) <- e.name) {
            v.name
        } else {
            throw UnexeceptedType("Function calf expression's function name is not a reference.")
        }

        let fn_decl = ctx.func_table.get(fn_name).getOrThrow()
        let func_ty = ctx.get_expr_ty(Call(e))
        let word_sz : ?InstructionSize = if (func_ty == void_type) {None} else {ty_inst_sz(func_ty)}
        let layout = ctx.get_layout(fn_decl).getOrThrow()

        let fg = StackCodeFragment()
        var rt_sz : UInt32 = 0
        if (let Some(wsz) <- word_sz) {
            fg.add_instruction([
                stack_expand(UInt32(wsz.length()))
            ])
            rt_sz = UInt32(wsz.length())
        }

        fg.append(generate_call(e.arg, label(fn_name), ret_sz: word_sz))
        if (layout.arg_size > 0) {
            fg.add_instruction([
                stack_shrink(UInt32(layout.arg_size))
            ])
        }
        return fg
    }

    func generate(e: IndexExpr) : StackCodeFragment {
        let fg = StackCodeFragment()
        fg.append(value_decay(e.be))
        fg.append(value_decay(e.index))
        fg.add_instruction([
            loadiw(UInt32(ctx.get_expr_size(e.be).getOrThrow())),
            mult(WordSz),
            add(WordSz)
        ])
        return fg
    }

    func generate(e: NumberLiteralExpr) : StackCodeFragment {
        let fg = StackCodeFragment()
        let ty = ctx.get_expr_ty(NumberLiteral(e))
        let value = UInt32.parse(e.num_str)

        if (ty == byte_type || ty == sbyte_type) {
            fg.add_instruction([
                loadi(UInt8(value))
            ])
        } else {
            fg.add_instruction([
                loadiw(value)
            ])
        }
        fg
    }

    func generate(e: StringLiteralExpr) : StackCodeFragment {
        let fg = StackCodeFragment()
        let ref = ctx.expr_ref_table.get(e.span.node_id).getOrThrow()
        fg.append(get_address(ref))
        fg
    }

    func generate(e: RefExpr) : StackCodeFragment {
        let fg = StackCodeFragment()
        let var_decl = ctx.expr_ref_table.get(e.span.node_id).getOrThrow()
        fg.append(get_address(var_decl))
        fg
    }

    func generate(e: IfExpr) : StackCodeFragment {
        let fg = StackCodeFragment()
        // let body_label = ctx.get_label()
        let else_label = ctx.get_label()
        let end_label = ctx.get_label()

        fg.append(value_decay(e.cond))
        fg.add_instruction([
            brf(label(else_label))
        ])

        fg.append(generate(e.body))
        fg.add_instruction([
            br(label(end_label))
        ])

        fg.add_instruction([
            label(else_label)
        ])

        if (let Some(else_body) <- e.else_body) {
            fg.append(generate(else_body))
        }

        fg.add_instruction([
            label(end_label)
        ])
        fg
    }

    func generate(e: ForExpr) : StackCodeFragment {
        let fg = StackCodeFragment()
        let rg_ty = if (let Ref(r) <- e.rg) {
            let r_ref = ctx.expr_ref_table.get(r.span.node_id).getOrThrow()
            let r_ty = r_ref.var_ty.getOrThrow()
            if (let Some(a) <- (r_ty as ArrayType)) {
                a
            } else {
                throw UnexeceptedType("For loop range variable is not an array.")
            }
        } else {
            throw UnexeceptedType("For loop range is not a reference.")
        }

        let rg_sz = rg_ty.size
        let ele_sz = rg_ty.element_type.size

        let start_label = ctx.get_label()
        let body_label = ctx.get_label()
        let end_label = ctx.get_label()

        // TODO 大坑啊，大坑。。。。。。。

        // 初始化
        fg.append(get_address(e.var_decl.getOrThrow()))
        fg.append(generate(e.rg))
        fg.add_instruction([
            indirect_store(WordSz)
        ])

        // 循环开始
        fg.add_instruction([
            label(start_label)
        ])
        fg.append(get_address(e.var_decl.getOrThrow()))
        fg.add_instruction([
            indirect_load(WordSz)
        ])
        fg.append(generate(e.rg))
        fg.add_instruction([
            loadiw(UInt32(rg_sz)),
            add(WordSz),
            StackCode.lt(WordSz),
            brf(label(end_label))
        ])

        fg.append(generate(e.body))

        fg.append(get_address(e.var_decl.getOrThrow()))
        fg.append(get_address(e.var_decl.getOrThrow()))
        fg.add_instruction([
            indirect_load(WordSz),
            loadiw(UInt32(ele_sz)),
            add(WordSz),
            indirect_store(WordSz),
            br(label(start_label)),
            label(end_label)
        ])

        return fg
    }

    func generate(e: WhileExpr) : StackCodeFragment {
        let fg = StackCodeFragment()
        let start_label = ctx.get_label()
        let end_label = ctx.get_label()

        fg.add_instruction([
            label(start_label)
        ])
        fg.append(value_decay(e.cond))
        fg.add_instruction([
            brf(label(end_label))
        ])

        fg.append(generate(e.body))
        fg.add_instruction([
            br(label(start_label)),
            label(end_label)
        ])
        fg
    }

    func generate(e: ReturnExpr) : StackCodeFragment {
        let fg = StackCodeFragment()
        let layout = ctx.get_layout(cur_fn.getOrThrow()).getOrThrow()
        if (let Some(ret_expr) <- e.val) {
            fg.add_instruction([
                load(FrameOffset(0), WordSz)
            ])
            fg.append(value_decay(ret_expr))
            fg.add_instruction([
                indirect_store(ty_inst_sz(ctx.get_expr_ty(ret_expr)))
            ])
        }
        fg.add_instruction([
            stack_shrink(layout.stack_size),
            ret
        ])
        fg
    }

    func generate_cast(t: ExprCastType, e: ExprStmt) : StackCodeFragment {
        let fg = StackCodeFragment()
        fg.append(value_decay(e))
        match (t) {
            case SignedEp =>
                fg.add_instruction([signed_expand])
            case UnsignedEp =>
                fg.add_instruction([expand])
            case Tr => 
                fg.add_instruction([
                    stack_shrink(3)
                ])
            case ToSigned | ToUnsigned =>
                // No operation needed
                ()
        }
        
        fg
    }

    func value_decay(e: ExprStmt) : StackCodeFragment {
        let fg = generate(e)
        let ty = ctx.get_expr_ty(e)
        if (is_lvalue(e)) {
            if (let Ref(r) <- e) {
                let r_vd = ctx.expr_ref_table.get(r.span.node_id).getOrThrow()
                let r_ty = r_vd.var_ty.getOrThrow()
                if (let Some(a) <- (r_ty as ArrayType)) {
                    return fg
                }
            }
            fg.add_instruction([
                indirect_load(ty_inst_sz(ty))
            ])
        }
        fg
    }

    func get_address(e: VarDecl) : StackCodeFragment {
        let fg = StackCodeFragment()
        let an = ctx.get_var_annotation(e).getOrThrow()
        let address_note = an.adr.getOrThrow()
        match (address_note) {
            case StackFrame(off) => 
                fg.add_instruction([
                    load_frame_offset,
                    loadiw(word_cast(off)),
                    add(WordSz)
                ])
            case Absolute(addr) =>
                fg.add_instruction([
                    loadiw(addr)
                ])
        }
        fg
    }

    func var_inst_sz(v: VarDecl) : InstructionSize {
        let ty = v.var_ty.getOrThrow()
        return ty_inst_sz(ty)
    }
    func ty_inst_sz(ty: TypeBase) : InstructionSize {

        if (ty == byte_type || ty == sbyte_type) {
            ByteSz
        } else {
            WordSz
        }
    }


    func frame_offset(off: Int64) : StackCodeFragment {
        let fg = StackCodeFragment()
        fg.add_instruction([
            load_frame_offset,
            loadiw(UInt32(off))
        ])
        fg
    }

    func generate_call(args: Array<ExprStmt>, func_addr: instruction_address, ret_sz!: ?InstructionSize=None) : StackCodeFragment {
        let fg = StackCodeFragment()
        args.reverse()
        var total_sz : UInt64 = 0
        for (arg in args) {
            fg.append(value_decay(arg))
            total_sz += ctx.get_expr_size(arg).getOrThrow()
        }

        if (let Some(sz) <- ret_sz) {
            fg.add_instruction([
                load_stack_offset,
                loadiw(UInt32(total_sz+sz.length())),
                StackCode.sub(WordSz)
            ])
        } else {
            fg.add_instruction([
                loadiw(0)
            ])
        }

        fg.add_instruction(call(func_addr))

        fg.add_instruction([
            stack_shrink(UInt32(WordSz.length()))
        ])
        return fg
    }

}
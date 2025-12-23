package Parser

import std.collection.*
import ir_structure.*
import std.convert.*

public class Parser {
    let tokens: Array<token>
    let cur = ArrayStack<Int>()
    let file_prefix : String
    var any_error = false

    public init(tokens: Array<token>, file_path!: String = "") {
        this.tokens = tokens
        cur.add(0)
        this.file_prefix = file_path
    }
    func tk() : token {
        if (let Some(idx) <- cur.peek() && idx < tokens.size) {
            return tokens[idx]
        } else {
            return token(EOF, -1, -1, "End of file")
        }
    }
    // func ahead(i: Int) : token {
    //     let idx = cur.peek().getOrThrow()
    //     return tokens[idx + i]
    // }
    func pre_try() {
        cur.add(cur.peek().getOrThrow())
    }
    func scc_try() {
        let v = cur.remove().getOrThrow()
        cur.remove()
        cur.add(v)
    }
    func fail_try() {
        cur.remove()
    }
    func assert_fail(msg: String) {
        error_report(msg)
        fail_try()
    }
    func error_report(msg: String) {
        any_error = true
        let ln = tk().line
        let col = tk().column
        println("parser error at ${file_prefix}:${ln}:${col}: ${msg}")
    }

    func seek_with_panic(msg: String, cb: ()-> Bool ) : Bool{
        while (!cb()) {
            error_report("Unexpected token: '${tk().lexeme}'.")
            if (let EOF <- tk().ty) {
                assert_fail(msg)
                return false
            }
            advance()
        }
        return true
    }

    // Stmt 错误恢复
    func sync_to_stmt() : Bool {
        while (true) {
            match (tk().ty) {
                case key_var | key_const | key_let |
                     key_func | key_main =>
                     return true
                case key_if | key_for | key_while | key_return =>
                    return true
                case identifier(_) | number(_) | string_lit(_) =>
                    return true
                case EOF =>
                    return false
                case brace_close | brace_open=>
                    return false
                case _ =>
                    advance()
            }
        }
        return false
    }

    func advance() {
        let v = cur.remove().getOrThrow()
        cur.add(v + 1)
    }

    func tk_spce() : Spce {
        return Spce(tk())
    }

    public func expect_unit() : ?ArrayList<Stmt> {
        let lst = expect_stmt_list()
        if (! cur.isEmpty()) {
            if (let EOF <- tk().ty) {
                lst
            } else {
                assert_fail("unexpected token after parsing completed")
                return None
            }
        }
        if (any_error) {
            return None
        }
        lst
    }

    public func expect_stmt_block() : ?StmtBlock {
        let sp = tk_spce()

        let s1 = seek_with_panic("expected '{' to start statement block") { =>
            match (tk().ty) {
                case brace_open => true
                case EOF => false
                case _ => false
            }
        }
        if (!s1) {
            sync_to_stmt()
        }

        if (let brace_open <- tk().ty) {
            advance()
        } else {
            assert_fail("expected '{' to start statement block")
            return None
        }

        let body = if (let Some(v) <- expect_stmt_list()) {
            v
        } else {
            return None
        }

        if (let brace_close <- tk().ty) {
            advance()
        } else {
            assert_fail("expected '}' to end statement block")
            return None
        }

        return StmtBlock(body, sp)
    }

    public func expect_stmt_list() : ?ArrayList<Stmt> {
        let body = ArrayList<Stmt>()
        while (true) {
            let st = expect_stmt()
            if (let Some(v) <- st) {
                body.add(v)
            } else {
                if (!sync_to_stmt()) {
                    break
                }
            }
        }
        body
    }

    public func expect_stmt() : ?Stmt {
        while (let comment(_) | breakline <- tk().ty) {
            advance()
        }

        match (tk().ty) {
            case key_var | key_const | key_let => 
                expect_var_decl().map({v => Stmt.Var(v)})
            case key_func | key_main =>
                expect_func_decl().map({f => Stmt.Func(f)})
            case _ =>
                expect_expr().map({e => Stmt.Expr(e)})
        }
    }
    func expect_var_decl() : ?VarDecl {
        let sp = tk_spce()
        let is_const : Bool
        let var_name : String
        let var_ty : ?TypeBase
        match (tk().ty) {
            case key_var | key_let => 
                is_const = false
                advance()
            case key_const => 
                is_const = true
                advance()
            case _ =>
                assert_fail("expected 'var' or 'const' to start variable declaration")
                return None
        }
        match (tk().ty) {
            case identifier(s) => 
                var_name = s
                advance()
            case _ =>
                assert_fail("expected identifier for variable name")
                return None
        }
        if (let colon <- tk().ty) {
            advance()
            if (let Some(v) <- expect_type()) {
                var_ty = v
            } else {
                return None
            }
        } else {
            var_ty = None
        }

        let init_expr = match (tk().ty) {
            case op_eq => 
                advance()
                expect_expr()
            case _ =>
                None<ExprStmt>
        }

        return VarDecl(var_name, init_expr, is_const, sp, var_ty: var_ty)
    }

    func expect_func_decl() : ?FuncDecl {
        let func_name : String
        let sp = tk_spce()
        match (tk().ty) {
            case key_func =>
                advance()
                if (let identifier(s) <- tk().ty) {
                    func_name = s
                    advance()
                } else {
                    assert_fail("expected identifier for function name")
                    return None
                }
            case key_main =>
                advance()
                func_name = "main"
            case _ =>
                return None
        }
        if (let paren_open <- tk().ty) {
            advance()
        } else {
            assert_fail("expected '(' after function name")
            return None
        }

        let params = ArrayList<ParamSpec>()
        while (let Some(p) <- expect_func_param()) {
            params.add(p)
        }

        if (let paren_close <- tk().ty) {
            advance()
        } else {
            assert_fail("expected ')' after function parameters")
            return None
        }

        let ret_type = if (let colon <- tk().ty) {
            advance()
            if (let Some(v) <- expect_type()) {
                v
            } else {
                return None
            }
        } else {
            void_type
        }

        let body = match (expect_stmt_block()) {
            case Some(b) => b
            case None => 
                return None
        }

        return FuncDecl(func_name, params.toArray(), body, ret_type, sp)

    }
    func expect_func_param() : ?ParamSpec {
        let sp = tk_spce()
        let var_name : String
        if (let identifier(s) <- tk().ty) {
            var_name = s
            advance()
        } else {
            return None
        }
        if (let colon <- tk().ty) {
            advance()
        } else {
            assert_fail("expected ':' after parameter name")
            return None
        }
        let var_ty = if (let Some(v) <- expect_type()) {
            v
        } else {
            assert_fail("expected type annotation after ':'")
            return None
        }
        if (let comma <- tk().ty) {
            // 消耗尾随逗号
            advance()
        }
        return ParamSpec(var_name, var_ty, sp)
    }

    // 表达式解析

    public func expect_expr() : ?ExprStmt {
        expect_binray_experssion_fn(binary_experssion_layers.size - 1)()
    }

    public func expect_binray_experssion_fn(idx: Int) : ()->?ExprStmt {
        let chd_fn = if (idx == 0) {
            expect_factor
        } else {
            expect_binray_experssion_fn(idx - 1)
        }
        {=>basic_binary_expr(chd_fn, binary_experssion_map(idx))}
    }

    public func basic_binary_expr(chd: ()->?ExprStmt, get_op: (token_type) -> ?BinaryOpType) : ?ExprStmt {
        let sp = Spce(tk())
        var lhs = if (let Some(v) <- chd()) {
            v
        } else {
            return None
        }

        while (true) {
            pre_try()
            let opt = if (let Some(v) <- get_op(tk().ty)) {
                v
            } else {
                fail_try()
                break
            }
            advance()

            let rhs = if (let Some(v) <- chd()) {
                scc_try()
                v
            } else {
                fail_try()
                break
            }
            lhs = Binary(BinaryExpr(opt, lhs, rhs, sp))
        }
        lhs
    }

    func expect_atomic_expr() : ? ExprStmt {
        let sp = Spce(tk())
        match (tk().ty) {
            case number(v) =>
                advance()
                return NumberLiteral(NumberLiteralExpr(v, sp))
            case string_lit(v) =>
                advance()
                return StringLiteral(StringLiteralExpr(v, sp))
            case identifier(v) =>
                advance()
                return Ref(RefExpr(v, sp))
            case _ =>
                return None
        }
    }

    func expect_suffix_expr() : ? ExprStmt {
        let sp = Spce(tk())
        var bsv = if (let Some(bs) <- expect_atomic_expr()) {
            bs
        } else {
            return None
        }

        while (true) {
            match (tk().ty) {
                // 函数调用
                case paren_open => 
                    // 函数调用
                    advance()
                    let arg = ArrayList<ExprStmt>()
                    while (let Some(av) <- expect_expr()) {
                        arg.add(av)
                        if (let comma <- tk().ty) {
                            advance()
                        } else {
                            break
                        }
                    }
                    if (let paren_close <- tk().ty) {
                        advance()
                        bsv = Call(CallExpr(bsv, arg.toArray(), sp));
                    } else {
                        assert_fail("expect ')'")
                        return None
                    }
                // 索引表达式
                case square_open => 
                    advance()
                    let idx_expr = if (let Some(e) <- expect_expr()) {
                        e
                    } else {
                        return None
                    }
                    if (let square_close <- tk().ty) {
                        advance()
                        bsv = Index(IndexExpr(bsv, idx_expr, sp))
                    } else {
                        assert_fail("expect ']'")
                        return None
                    }
                // 路径表达式
                case dot => 
                    advance()
                    let member_name = if (let identifier(nm) <- tk().ty) {
                        advance()
                        nm
                    } else {
                        assert_fail("expect identifier after '.'")
                        return None
                    }
                    bsv = Member(MemberExpr(bsv, member_name, sp))
                case _ => 
                    break
            }
        }
        return bsv
    }

    func expect_factor() : ?ExprStmt {
        let sp = Spce(tk())
        match (tk().ty) {
            // 前缀表达式
            
            case paren_open =>
                advance()
                let rt = expect_expr()
                if (let paren_close <- tk().ty) {
                    advance()
                } else {
                    assert_fail("expect ')'")
                    return None
                }
                rt
            
            // 控制流表达式

            // IF表达式
            case key_if =>
                advance()
                if (let paren_open <- tk().ty) {
                    advance()
                } else {
                    assert_fail("expect '(' after 'if'")
                    return None
                }

                let cond = if (let Some(e) <- expect_expr()) {
                    e
                } else {
                    return None
                }
                if (let paren_close <- tk().ty) {
                    advance()
                } else {
                    assert_fail("expect ')'")
                    return None
                }

                let body = if (let Some(e) <- expect_stmt_block()) {
                    e
                } else {
                    return None
                }

                let else_stmt :?StmtBlock = if (let key_else <- tk().ty) {
                    advance()
                    expect_stmt_block()
                } else {
                    None
                }
                return If(IfExpr(cond, body, else_stmt, sp))

            // FOR表达式
            case key_for =>
                advance()
                if (let paren_open <- tk().ty) {
                    advance()
                } else {
                    assert_fail("expect '(' after 'if'")
                    return None
                }

                let var_name = if (let identifier(v) <- tk().ty) {
                    advance()
                    v
                } else {
                    assert_fail("expect a identifier in for-loop")
                    return None
                }

                if (let key_in <- tk().ty) {
                    advance()
                } else {
                    assert_fail("expect key-in")
                    return None
                }

                let expr = if (let Some(e) <- expect_expr()) {
                    e
                } else {
                    return None
                }

                if (let paren_close <- tk().ty) {
                    advance()
                } else {
                    assert_fail("expect ')'")
                    return None
                }

                let body = if (let Some(v) <- expect_stmt_block()) {
                    v
                } else {
                    return None
                }

                return For(ForExpr(var_name, expr, body, sp))
            
            case key_while => 
                advance()
                if (let paren_open <- tk().ty) {
                    advance()
                } else {
                    assert_fail("expect '(' after 'while'")
                    return None
                }

                let cond = if (let Some(e) <- expect_expr()) {
                    e
                } else {
                    return None
                }
                if (let paren_close <- tk().ty) {
                    advance()
                } else {
                    assert_fail("expect ')'")
                    return None
                }

                let body = if (let Some(e) <- expect_stmt_block()) {
                    e
                } else {
                    return None
                }

                return While(WhileExpr(cond, body, sp))

            case key_return =>
                advance()
                let ret_expr = if (let Some(e) <- expect_expr()) {
                    e
                } else {
                    None<ExprStmt>
                }
                return Return(ReturnExpr(ret_expr, sp))

            case v =>
                if (let Some(uop) <- unary_op_from_token(v)) {
                    // 前缀表达式
                    advance()
                    let operand = if (let Some(e) <- expect_factor()) {
                        e
                    } else {
                        return None
                    }
                    return Unary(UnaryExpr(uop, operand, sp))
                } else {
                    // 后缀表达式
                    return expect_suffix_expr()
                }

        }

    }

    // 类型表达式，形式类似于C语言的类型表达式
    public func expect_type() : ?TypeBase {
        if (let fn_wrapper <- expect_type_fp()) {
            return fn_wrapper(None)
        } else {
            return None
        }
    }
    // C风格的类型表达式太混沌了，有人托梦让我这样写
    public func expect_type_fp() : (?TypeBase)->?TypeBase {
        let stk = ArrayQueue<type_component>()

        func clr_stk(bs: ?TypeBase) : ?TypeBase {
            var cur_type : TypeBase
            if (let Some(basety) <- bs) {
                cur_type = basety
            } else {
                if (let Some(Base(v)) <- (stk.peek())) {
                    cur_type = v
                    stk.remove()
                } else {
                    return None
                }
            }

            while (!stk.isEmpty()) {
                match (stk.remove().getOrThrow()) {
                    case Pointer => 
                        cur_type = PointerType(cur_type)
                    case Array(sz) => 
                        cur_type = ArrayType(cur_type, sz)
                    case Base(_) => 
                        return None
                }
            }
            return cur_type
        }

        let const_ret = { c:?TypeBase =>
            { _:?TypeBase =>
                c
            }
        }
        let none_ret = const_ret(None)
        var top_wrapper : ?((?TypeBase)->?TypeBase) = None

        while (true) {
            match (tk().ty) {
                case key_int =>
                    advance()
                    stk.add(Base(int_type))
                case key_uint =>
                    advance()
                    stk.add(Base(uint_type))
                case key_byte =>
                    advance()
                    stk.add(Base(byte_type))
                case key_sbyte =>
                    advance()
                    stk.add(Base(sbyte_type))
                case key_void =>
                    advance()
                    stk.add(Base(void_type))
                
                case star =>
                    advance()
                    stk.add(Pointer)
                case square_open =>
                    advance()
                    let sz_expr = if (let number(n) <- tk().ty) {
                        advance()
                        UInt64.parse(n)
                    } else {
                        assert_fail("expect array size")
                        return none_ret
                    }
                    if (let square_close <- tk().ty) {
                        advance()
                    } else {
                        assert_fail("expect ']'")
                        return none_ret
                    }
                    stk.add(type_component.Array(UInt32(sz_expr)))
                case paren_open =>
                    advance()
                    if (let None <- top_wrapper) {
                        top_wrapper = clr_stk
                    } else {
                        assert_fail("multi-nonnested parentheses in type expression are not allowed")
                        return none_ret
                    }
                    top_wrapper = expect_type_fp()
                    if (let paren_close <- tk().ty) {
                        advance()
                    } else {
                        assert_fail("expect ')'")
                        return none_ret
                    }
                case _ =>
                    break
            }
        }
        if (let Some(twf) <- top_wrapper) {
            {e => twf(clr_stk(e)) }
        } else {
            return clr_stk
        }
    }
}

enum type_component {
    | Base(TypeBase)
    | Pointer
    | Array(UInt32)
}
package Parser

import std.collection.*
import ir_structure.*

// TODO 需要类型标识符的解析。

public class Parser {
    let tokens: Array<token>
    let cur = ArrayStack<Int>()

    public init(tokens: Array<token>) {
        this.tokens = tokens
        cur.add(0)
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
        let ln = tk().line
        let col = tk().column
        println("parser error at ${ln}:${col}: ${msg}")
        fail_try()
    }
    func advance() {
        let v = cur.remove().getOrThrow()
        cur.add(v + 1)
    }
    func tk_spce() : Spce {
        return Spce(tk())
    }

    public func expect_stmt_block() : ?StmtBlock {
        let sp = tk_spce()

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
        while (let Some(v) <- expect_stmt()) {
            body.add(v)
        }
        if (cur.isEmpty()) {
            return None
        }
        body
    }

    public func expect_stmt() : ?Stmt {
        while (let comment(_) <- tk().ty) {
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
        let init_expr = match (tk().ty) {
            case op_eq => 
                advance()
                expect_expr()
            case _ =>
                None<ExprStmt>
        }

        return VarDecl(var_name, init_expr, is_const, sp)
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
        let body = match (expect_stmt_block()) {
            case Some(b) => b
            case None => 
                return None
        }

        return FuncDecl(func_name, params.toArray(), body, sp)

    }
    func expect_func_param() : ?ParamSpec {
        // TODO 类型系统扩展点
        let var_name : String
        if (let identifier(s) <- tk().ty) {
            var_name = s
            advance()
        } else {
            return None
        }
        if (let comma <- tk().ty) {
            // 消耗尾随逗号
            advance()
        }
        return ParamSpec(var_name)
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
}
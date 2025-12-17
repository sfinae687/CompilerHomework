package CompilerMain

import std.fs.*
import std.io.*
import std.env.*
import std.collection.*
import Lexer.*
import Parser.*
import ir_structure.*

func file_data(p: Path) : String {
    let f = File(p, Read)
    var s = StringBuilder()
    for (d in readToEnd(f)) {
        s.append(Rune(d))
    }
    return s.toString()
}

func change_ext(fp: Path, e: String) : Path {
    let pp = fp.parent
    let out_name = fp.fileNameWithoutExtension + e
    pp.join(out_name)
}

func check_tok_error(tok: Array<token>) : Bool {
    var any_unr = false
    let un_rec = tok.iterator().filter({
        t => if (let Unrecongnized <- t.ty) {true} else {false}
    })
    for (ur in un_rec) {
        any_unr = true
        println("Unrecongnized token at ${ur.line}:${ur.column}: '${ur.lexeme}'")
    }
    return ! any_unr
}

func lex_file(fp: Path) {

    let out_path = change_ext(fp, ".tok")
    println("Lexing file: ${fp.toString()}")
    println("Token Output Path: ${out_path.toString()}")

    let str = file_data(fp)
    let lx = Lexer(fp.toString())
    let out_file = File(out_path, Write)
    let out_stm = StringWriter(out_file)

    let ans = lx.tokenize(str.iterator().map({u => Rune(u)}))
    

    if (check_tok_error(ans.toArray())) {
        println("There is ${ans.size} token")
        println("token_type\t\tlin\tcol\t lexeme")
        out_stm.writeln("token_type\t\tlin\tcol\t lexeme")
        for (tk in ans) {
            println(tk.toString())
            out_stm.writeln(tk.toString())
        }
        out_stm.flush()
        out_file.close()
    } else {
        println("Lexing failed due to unrecongnized tokens.")
    }
}

func parse_file(fp: Path) {
    let out_path = change_ext(fp, ".ast")
    let str = file_data(fp)

    println("Parsing file: ${fp}")
    println("Output file : ${out_path}")
    
    let lexer = Lexer(fp.toString())
    let tks = lexer.tokenize(str.iterator().map({u => Rune(u)})).toArray()
    
    if (! check_tok_error(tks)) {
        return 
    }

    let parser = Parser(tks, file_path: fp.toString())
    let ast = parser.expect_stmt_list()
    let out_file = File(out_path, Write)
    if (let Some(v) <- ast) {
        dump_ast(v, getStdOut())
        dump_ast(v, out_file)
        out_file.close()
    } else {
        println("Some error occurs! Parse finished.")
    }
}

func sa_file(fp: Path) {
    let out_path = change_ext(fp, ".ast")
    let str = file_data(fp)

    println("Parsing file: ${fp}")
    println("Output file : ${out_path}")
    
    let lexer = Lexer(fp.toString())
    let tks = lexer.tokenize(str.iterator().map({u => Rune(u)})).toArray()
    
    if (! check_tok_error(tks)) {
        return 
    }

    let parser = Parser(tks, file_path: fp.toString())
    let ast = parser.expect_unit()
    let out_file = File(out_path, Write)
    if (let Some(v) <- ast) {
        let a_parser = AnnotatedParser()
        a_parser.add_unit(v)
        let ctx = a_parser.annotate()

        let out_st = ArrayList<Stmt>()
        for (s in ctx.global_variable.values()) {
            out_st.add(Var(s))
        }
        for (s in ctx.func_table.values()) {
            out_st.add(Func(s))
        }
        for ((k, v) in ctx.unamed_static) {
            println("Hint: Unnamed static at ${v.var_name}: ${k}")
            out_st.add(Var(v))
        }

        if (a_parser.error_count > 0) {
            println("Semantic analysis completed with ${a_parser.error_count} error(s).")
        } else {
            dump_ast(out_st, getStdOut(), context: ctx)
            dump_ast(out_st, out_file, context: ctx)
        }
    }
}

func gen_code_file(fp: Path) {
    let out_path = change_ext(fp, ".stk")
    let str = file_data(fp)
    
    let lexer = Lexer(fp.toString())
    let tks = lexer.tokenize(str.iterator().map({u => Rune(u)})).toArray()
    
    if (! check_tok_error(tks)) {
        return 
    }

    let parser = Parser(tks, file_path: fp.toString())
    let ast = parser.expect_unit()
    if (let Some(v) <- ast) {
        let a_parser = AnnotatedParser()
        a_parser.add_unit(v)
        let ctx = a_parser.annotate()

        if (a_parser.error_count > 0) {
            println("Semantic analysis completed with ${a_parser.error_count} error(s).")
            return
        }

        let codegen = CodeGenerator(ctx)
        let stk_code = codegen.generate()

        let out_file = File(out_path, Write)
        out_file.write(stk_code.toString().toArray())
    }
}

func process_file(fp: Array<Path>, stage: Int, final_file: String) {
    let sz = fp.size


    let tokens = ArrayList<Array<token>>()
    for (p in fp) {
        println("Lexing file: ${p.toString()}")
        let lexer = Lexer(p.toString())
        let str = file_data(p)
        let tks = lexer.tokenize(str.iterator().map({u => Rune(u)})).toArray()
        tokens.add(tks)
    }

    if ((stage & ps_lex) != 0) {
        for (i in 0..sz) {
            let p = fp[i]
            let tks = tokens[i]
            let out_path = change_ext(p, ".tok")
            println("Token Output Path: ${out_path.toString()}")
            let out_file = File(out_path, Write)
            let out_stm = StringWriter(out_file)
            for (tk in tks) {
                out_stm.write(tk.toString())
            }
        }
    }

    if (ps_parse > stage) {
        return
    }

    let asts = ArrayList<ArrayList<Stmt>>()
    for (i in 0..sz) {
        let p = fp[i]
        let tks = tokens[i]
        println("Parsing file: ${p}")
        let parser = Parser(tks, file_path: p.toString())
        let ast = parser.expect_stmt_list()
        if (let Some(v) <- ast) {
            asts.add(v)
        } else {
            println("Some error occurs! Parse finished.")
            return
        }
    }

    if ((stage & ps_parse) != 0) {
        for (i in 0..sz) {
            let p = fp[i]
            let ast = asts[i]
            let out_path = change_ext(p, ".ast")
            println("AST Output file : ${out_path}")
            let out_file = File(out_path, Write)
            dump_ast(ast, out_file)
        }
    }

    if (ps_sa > stage) {
        return
    }

    let a_parser = AnnotatedParser()
    for (ast in asts) {
        a_parser.add_unit(ast)
    }

    let ctx = a_parser.annotate()

    if (a_parser.error_count > 0) {
        println("Semantic analysis completed with ${a_parser.error_count} error(s).")
        return
    }

    if ((stage & ps_sa) != 0) {
        let out_path = change_ext(Path(final_file), ".aast")
        println("AAST Output file : ${out_path}")
        let out_file = File(out_path, Write)
        let out_st = ArrayList<Stmt>()
        for (s in ctx.global_variable.values()) {
            out_st.add(Var(s))
        }
        for (s in ctx.func_table.values()) {
            out_st.add(Func(s))
        }
        dump_ast(out_st, out_file, context: ctx)
    }

    if (ps_gen > stage) {
        return
    }

    if ((stage & ps_gen) != 0) {
        println("Generating STK code...")
        let out_path = change_ext(Path(final_file), ".stk")
        let codegen = CodeGenerator(ctx)
        let stk_code = codegen.generate()
        println("STK Output file : ${out_path}")
        stk_code.link()
        let out_file = File(out_path, Write)
        out_file.write(stk_code.toString().toArray())
    }

}
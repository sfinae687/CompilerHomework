package CompilerPipeline

import std.fs.*
import std.io.*
import std.collection.*
import ir_structure.*
import Lexer.*
import Parser.*

public const ps_lex = 0x1
public const ps_parse = 0x2
public const ps_sa = 0x4
public const ps_gen = 0x8
public const ps_link = 0x10

public func process_file(fp: Array<Path>, stage: Int, final_file: String) : ?StackCodeFragment {
    let sz = fp.size


    let tokens = ArrayList<Array<token>>()
    for (p in fp) {
        println("Lexing file: ${p.toString()}")
        let lexer = Lexer(p.toString())
        let str = file_data(p)
        let tks = lexer.tokenize(str.iterator().map({u => Rune(u)})).toArray()
        tokens.add(tks)
    }

    var any_lex_error = false
    for (i in 0..sz) {
        let p = fp[i]
        let tks = tokens[i]
        for (tk in tks) {
            if (let token_type.Unrecongnized <- tk.ty) {
                println("Lexical error in file ${p.toString()}: Unrecognized token '${tk.lexeme}' at line ${tk.line}, column ${tk.column}")
                any_lex_error = true
            }
        }
    }

    if (any_lex_error) {
        return None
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
                out_stm.writeln(tk.toString())
            }
            out_stm.flush()
            out_file.close()
        }
    }

    if (ps_parse > stage) {
        return None
    }

    let asts = ArrayList<ArrayList<Stmt>>()
    for (i in 0..sz) {
        let p = fp[i]
        let tks = tokens[i]
        println("Parsing file: ${p}")
        let parser = Parser(tks, file_path: p.toString())
        let ast = parser.expect_unit()
        if (let Some(v) <- ast) {
            asts.add(v)
        } else {
            println("Some error occurs! Parse finished.")
            return None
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
            out_file.close()
        }
    }

    if (ps_sa > stage) {
        return None
    }

    let a_parser = AnnotatedParser()
    for (ast in asts) {
        a_parser.add_unit(ast)
    }

    let ctx = a_parser.annotate()

    if (a_parser.error_count > 0) {
        println("Semantic analysis completed with ${a_parser.error_count} error(s).")
        return None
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
        out_file.close()
    }

    if (ps_gen > stage) {
        return None
    }

    if ((stage & ps_gen) != 0) {
        println("Generating STK code...")
        let out_path = change_ext(Path(final_file), ".stk")
        let codegen = CodeGenerator(ctx)
        let stk_code = codegen.generate()
        println("STK Output file : ${out_path}")
        if ((stage & ps_link) != 0) {
            stk_code.link()
        }
        let out_file = File(out_path, Write)
        out_file.write(stk_code.toString().toArray())
        out_file.close()
        return stk_code
    }

    return None
}
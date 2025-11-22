package CompilerMain

import std.fs.*
import std.io.*
import std.argopt.*
import std.collection.*
import Lexer.*

let art_opt_sp = [
    Short(r'd', RequiredValue)
]

func file_data(p: Path) : String {
    let f = File(p, Read)
    var s = StringBuilder()
    for (d in readToEnd(f)) {
        s.append(Rune(d))
    }
    return s.toString()
}

func lex_file(fp: Path) {

    let pp = fp.parent
    let out_name = fp.fileNameWithoutExtension + ".tok"
    let out_path = pp.join(out_name)

    println("Lexing file: ${fp.toString()}")
    println("Token Output Path: ${out_path.toString()}")

    let str = file_data(fp)
    let lx = Lexer(fp.toString())
    let out_file = File(out_path, Write)
    let out_stm = StringWriter(out_file)

    let ans = lx.tokenize(str.iterator().map({u => Rune(u)}))
    
    let un_rec = ans.iterator().filter({
        t => if (let Unrecongnized <- t.ty) {true} else {false}
    })

    var any_unr = false
    for (ur in un_rec) {
        any_unr = true
        println("Unrecongnized token at ${ur.line}:${ur.column}: '${ur.lexeme}'")
    }

    if (! any_unr) {
        println("There is ${ans.size} token")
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

main(arg: Array<String>) {
    var input_path = ArrayList<Path>()

    let p_opt = parseArguments(arg, art_opt_sp)

    if (p_opt.options.contains("d")) {
        if (let Some(dir_path) <- p_opt.options.get("d")) {
            let dp = Path(dir_path)
            let dpi = FileInfo(dp)
            if (dpi.isDirectory()) {
                for (ent in Directory.readFrom(dp)) {
                    if (ent.isRegular() && ent.path.extensionName == "cj") {
                        input_path.add(ent.path)
                    }
                }
            } else {
                println("Error: The path provided for -d is not a directory")
                return
            }
        } else {
            println("Error: No directory path provided for -d option")
            return
        }
    }

    for (p in input_path) {
        lex_file(p)
        println("")
    }

}
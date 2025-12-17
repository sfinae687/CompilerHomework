package CompilerMain

import std.fs.*
import std.argopt.*
import std.collection.*

let art_opt_sp = [
    Short(r'd', RequiredValue),
    Short(r'o', RequiredValue),
    Long("lex", NoValue),
    Long("ast", NoValue),
    Long("sa", NoValue),
    Long("gen", NoValue)
]

const ps_lex = 0x1
const ps_parse = 0x2
const ps_sa = 0x4
const ps_gen = 0x8

main(arg: Array<String>) {
    var input_path = ArrayList<Path>()
    var pst : (Path)->Unit = gen_code_file
    var cs = 0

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

    if (p_opt.options.contains("lex")) {
        pst = lex_file
        cs |= ps_lex
    }
    if (p_opt.options.contains("ast")) {
        pst = parse_file
        cs |= ps_parse
    }
    if (p_opt.options.contains("sa")) {
        pst = sa_file
        cs |= ps_sa
    }
    if (p_opt.options.contains("gen")) {
        pst = gen_code_file
        cs |= ps_gen
    }
    if (cs == 0) {
        cs |= ps_gen
    }

    for (p in p_opt.nonOptions) {
        input_path.add(Path(p))
    }

    let final_file = if (p_opt.options.contains("o")) {
        if (let Some(ofp) <- p_opt.options.get("o")) {
            ofp
        } else {
            "out"
        }
    } else {
        if (let Some(v) <- input_path.first) {
            v.toString()
        } else {
            eprintln("Error: No input files provided")
            return 
        }
    }


    process_file(input_path.toArray(), cs, final_file)
}
package CompilerMain

import std.fs.*
import std.argopt.*
import std.collection.*
import CompilerPipeline.*

let art_opt_sp = [
    Short(r'd', RequiredValue),
    Short(r'o', RequiredValue),
    Long("lex", NoValue),
    Long("ast", NoValue),
    Long("sa", NoValue),
    Long("gen", NoValue),
    Long("link", NoValue)
]

main(arg: Array<String>) {
    var input_path = ArrayList<Path>()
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
        cs |= ps_lex
    }
    if (p_opt.options.contains("ast")) {
        cs |= ps_parse
    }
    if (p_opt.options.contains("sa")) {
        cs |= ps_sa
    }
    if (p_opt.options.contains("gen")) {
        cs |= ps_gen
    }
    if (p_opt.options.contains("link")) {
        cs |= ps_link
    }
    if ((cs & 0xf) == 0) {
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
    return
}
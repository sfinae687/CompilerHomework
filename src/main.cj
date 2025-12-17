package CompilerMain

import std.fs.*
import std.argopt.*
import std.collection.*

let art_opt_sp = [
    Short(r'd', RequiredValue),
    Long("lex", NoValue),
    Long("ast", NoValue),
    Long("sa", NoValue),
    Long("gen", NoValue)
]

enum compile_stage {
    | ps_lex
    | ps_parse
    | ps_sa
}

main(arg: Array<String>) {
    var input_path = ArrayList<Path>()
    var pst : (Path)->Unit = gen_code_file
    input_path.add(Path("/home/ll06/info/CST-2025/example/function_test1.cj"))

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
    }
    if (p_opt.options.contains("ast")) {
        pst = parse_file
    }
    if (p_opt.options.contains("sa")) {
        pst = sa_file
    }

    for (pi in p_opt.nonOptions) {
        input_path.add(Path(pi))
    }

    for (p in input_path) {
        pst(p)
        println("")
    }

}
package CompilerMain

import std.fs.*
import std.io.*
import Lexer.*

func file_data(p: String) : String {
    let f = File(p, Read)
    var s = StringBuilder()
    for (d in readToEnd(f)) {
        s.append(Rune(d))
    }
    return s.toString()
}

main(arg: Array<String>) {
    var input_path = if (arg.size < 2) {
        "./test.cj"
    } else {
        arg[1]
    }

    let str = file_data(input_path)

    let lx = Lexer(input_path)

    let ans = lx.tokenize(str.iterator().map({u => Rune(u)}))
    println("There is ${ans.size} token")
    for (tk in ans) {
        println(tk.toString())
    }
}
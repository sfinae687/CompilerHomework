let in_port : byte*
let out_port : byte* = in_port + 1

func puts(str: byte*) {
    while (*str != 0) {
        *out_port = *str
        str = str + 1
    }
    return
}
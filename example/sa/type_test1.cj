func foo(x: int) : int {
    return x + 1
}
main() {
    foo(1)
    let v3 : byte
    let v1 : byte[12]
    let v2 : byte*
    let v4 : byte(*)[12]
    let v5 : byte*[12]

    // cdecl 对此的输出 ：
    // declare v6 as array 12 of pointer to array 12 of pointer to int
    let v6 : int *(*[12])[12]

    let v7 = v6[10]
    let v8 = *v6
    let v9 = &v8
}
main() {
    let v1 = "Hello"
    let v2 = "Bye"
    let v3 = 00
    let v4 = 11
    let v5 = v3 + v4
    let v6 = (v3 + v4 * 2) / 100
    let v7 = (v1 + v3) * v3
    let v8 = if (v1 + v2 == "HelloBye") {
        "YES"
    } else {
        "NO"
    }
    let v9 = v1[1][2]
    let v10 = v1.length.val
    let v11 = *v1
    let v12 = &v11
    let v13 = !v12
    print("hello", +v1 + (-v2), v6, v6 * 100)
}
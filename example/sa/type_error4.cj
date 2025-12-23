func foo(a: int* ) {

}

main() {
    let v0 = 1234
    foo(1)
    foo(&v0)
    while (foo(&v0)) {

    }
}
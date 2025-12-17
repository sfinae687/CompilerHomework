let in_port : byte*
let out_port : byte* = in_port + 1
func print_signed(n: int) {
    let neg_sym = 45
    if (n < 0) {
        *out_port = neg_sym
        n = -n
    }
    print_unsigned(n)
    return
}
func print_unsigned(n : uint) {
    let zero_sym = 48
    if (n >= 10) {
        print_unsigned(n / 10)
        *out_port = zero_sym + (n % 10)
    } else {
        if (n < 10) {
            *out_port = zero_sym + n
        }
    }

    return
}

func getchar() : byte {
    return *in_port
}

func puts(str: byte*) {
    while (*str != 0) {
        *out_port = *str
        str = str + 1
    }
    return
}
package ir_structure

public enum token_type {
    | Unrecongnized
    | identifier(String)
    | number(String)
    | string_lit(String)
    | comment(String)
    | op_add
    | op_sub
    // | op_mul // 因为添加了 star 符号，所以改名
    | op_div
    | op_mod
    | op_eq
    | paren_open
    | paren_close
    | brace_open
    | brace_close
    | square_open
    | square_close
    | angle_open
    | angle_close
    | colon
    | comma
    | dot
    | star
    | and
    | land
    | lor
    | lnot
    | op_leq
    | op_neq
    | le
    | lt
    | ge
    | gt
    | key_func
    | key_if
    | key_for
    | key_return
    | key_in
    | key_var
    | key_let
    | key_const
    | key_while
    | key_main
    | key_else

    | key_int
    | key_uint
    | key_byte
    | key_sbyte
    | key_void

    | breakline
    | EOF
}

public func check_key_workd(str: String): Option<token_type> {
    match (str) {
        case "func" => key_func
        case "let" => key_let
        case "var" => key_var
        case "if" => key_if
        case "for" => key_for
        case "return" => key_return
        case "in" => key_in
        case "main" => key_main
        case "else" => key_else
        case "while" => key_while
        case "byte" => key_byte
        case "sbyte" => key_sbyte
        case "int" => key_int
        case "uint" => key_int
        case "void" => key_void
        case _ => None
    }
}

public func check_sym1(str: String): Option<token_type> {
    match (str) {
        case "+" => token_type.op_add
        case "-" => token_type.op_sub
        case "*" => token_type.star
        case "/" => token_type.op_div
        case "%" => token_type.op_mod
        case "(" => token_type.paren_open
        case ")" => token_type.paren_close
        case "{" => token_type.brace_open
        case "}" => token_type.brace_close
        case "=" => token_type.op_eq
        case "[" => token_type.square_open
        case "]" => token_type.square_close
        case "<" => token_type.lt
        case ">" => token_type.gt
        case ":" => token_type.colon
        case "," => token_type.comma
        case "." => token_type.dot
        case "&" => token_type.and
        case "!" => token_type.lnot
        case _ => None
    }
}

public func check_sym2(str: String): Option<token_type> {
    match (str) {
        case "//" => token_type.comment(String())
        case '/*' => token_type.comment(String())
        case "!=" => token_type.op_neq
        case "==" => token_type.op_leq
        case "&&" => token_type.land
        case "||" => token_type.lor
        case "<=" => token_type.le
        case ">=" => token_type.ge
        case _ => None
    }
}

public func toString(tk: token_type) {
    match (tk) {
        case Unrecongnized => "Unrecongnized"
        case identifier(_) => "identifier"
        case number(_) => "number"
        case string_lit(_) => "string_lit"
        case op_add => "op_add"
        case op_sub => "op_sub"
        case op_mod => "op_mod"
        case star => "star"
        case op_div => "op_div"
        case paren_open => "paren_open"
        case paren_close => "paren_close"
        case brace_open => "brace_open"
        case brace_close => "brace_close"
        case key_func => "key_func"
        case key_if => "key_if"
        case key_for => "key_for"
        case key_return => "key_return"
        case key_in => "key_in"
        case key_var => "key_var"
        case key_let => "key_let"
        case key_const => "key_const"
        case key_main => "key_main"
        case comment(_) => "comment"
        case op_eq => "op_eq"
        case square_open => "square_open"
        case square_close => "square_close"
        case angle_open => "angle_open"
        case angle_close => "angle_close"
        case colon => "colon"
        case comma => "comma"
        case op_neq => "op_neq"
        case op_leq => "op_leq"
        case dot => "dot"
        case key_else => "key_else"
        case and => "and"
        case land => "land"
        case lor => "lor"
        case lnot => "lnot"
        case le => "le"
        case lt => "lt"
        case ge => "ge"
        case gt => "gt"
        case key_while => "key_while"
        case key_int => "key_int"
        case key_uint => "key_uint"
        case key_byte => "key_byte"
        case key_sbyte => "key_sbyte"
        case key_void => "key_void"

        case breakline => "[nl]"
        case EOF => "[EOF]"
    }
}

public struct token {
    public let ty: token_type
    public let line: Int64
    public let column: Int64
    public let lexeme: String

    public init(ty: token_type, line: Int64, column: Int64, lexeme: String) {
        this.ty = ty
        this.line = line
        this.column = column
        this.lexeme = lexeme
    }

    public func toString(): String {
        let tos = toString(ty)
        tos + if (tos.size < 8) {
            "\t\t\t"
        } else {
            '\t\t'
        } + line.toString() + "\t " + column.toString() + "\t " + lexeme
    }
}

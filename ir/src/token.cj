package ir_structure

public enum token_type {
    | Unrecongnized
    | identifier(String)
    | number(String)
    | string_lit(String)
    | comment(String)

    | op_add
    | op_sub
    | op_mul
    | op_div
    | op_eq
    | op_leq
    | op_neq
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

    | key_func
    | key_if
    | key_for
    | key_return
    | key_in
    | key_var
    | key_let
    | key_const
    | key_main
    | key_else

    | EOF
}

public func check_key_workd(str: String) : Option<token_type> {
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
        case _ => None
    }
}

public func check_sym1(str: String) : Option<token_type> {
    match (str) {
        case "+" => token_type.op_add
        case "-" => token_type.op_sub
        case "*" => token_type.op_mul
        case "/" => token_type.op_div
        case "(" => token_type.paren_open
        case ")" => token_type.paren_close
        case "{" => token_type.brace_open
        case "}" => token_type.brace_close
        case "=" => token_type.op_eq
        case "[" => token_type.square_open
        case "]" => token_type.square_close
        case "<" => token_type.angle_open
        case ">" => token_type.angle_close
        case ":" => token_type.colon
        case "," => token_type.comma
        case "." => token_type.dot
        case _ => None
    }
}
public func check_sym2(str: String) : Option<token_type> {
    match (str) {
        case "//" => token_type.comment(String())
        case "!=" => token_type.op_neq
        case "==" => token_type.op_leq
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
        case op_mul => "op_mul"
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
        case EOF => "EOF"
    }
}

public struct token {
    public let ty : token_type
    public let line : Int64
    public let column : Int64
    public let lexeme : String

    public init(ty : token_type, line : Int64, column : Int64, lexeme : String) {
        this.ty = ty
        this.line = line
        this.column = column
        this.lexeme = lexeme
    }

    public func toString() : String {
        let tos = toString(ty)
        tos + if (tos.size < 8) {"\t\t\t"} else {'\t\t'} + line.toString() + "\t " + column.toString() + "\t " + lexeme
    }

}


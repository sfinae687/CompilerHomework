package Lexer

import std.collection.*
import std.unicode.*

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
}

public func toString(tk: token_type) {
    match (tk) {
        case Unrecongnized => "Unrecongnized"
        case identifier(s) => "identifier"
        case number(s) => "number"
        case string_lit(s) => "string_lit"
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
        case comment(s) => "comment"
        case op_eq => "op_eq"
        case square_open => "square_open"
        case square_close => "square_close"
        case angle_open => "angle_open"
        case angle_close => "angle_close"
        case colon => "colon"
        case comma => "comma"
        case op_neq => "op_neq"
        case dot => "dot"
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

public class Lexer {
    var path : String
    var lin : Int64 = 1
    var col : Int64 = 0

    var buffer = StringBuilder()
    var state : UInt8 = 0
    var ch : Rune = '\0'
    var is_finish = false

    public init(path : String) {
        this.path = path
    }

    public func tokenize(str : Iterator<Rune>) : ArrayList<token>  {
        var tokens = ArrayList<token>()

        func next_char() : Bool {
            let ci = str.next()

            if (ch == r'\n') {
                col = 0
                lin++
            }

            if (let Some(c) <- ci) {
                ch = c
                col++
                return true
            } else {
                is_finish = true
                return false
            }
        }
        func post_token() {
            buffer.reset()
            state = 0
        }
        func check_sym1(str: String) : Option<token_type> {
            match (str) {
                case "+" => Some(token_type.op_add)
                case "-" => Some(token_type.op_sub)
                case "*" => Some(token_type.op_mul)
                case "/" => Some(token_type.op_div)
                case "(" => Some(token_type.paren_open)
                case ")" => Some(token_type.paren_close)
                case "{" => Some(token_type.brace_open)
                case "}" => Some(token_type.brace_close)
                case "=" => Some(token_type.op_eq)
                case "[" => Some(token_type.square_open)
                case "]" => Some(token_type.square_close)
                case "<" => Some(token_type.angle_open)
                case ">" => Some(token_type.angle_close)
                case ":" => Some(token_type.colon)
                case "," => Some(token_type.comma)
                case "." => Some(token_type.dot)
                case _ => None
            }
        }
        func check_sym2(str: String) : Option<token_type> {
            match (str) {
                case "//" => Some(token_type.comment(String()))
                case "!=" => Some(token_type.op_neq)
                case _ => None
            }
        }
        func check_key_workd(str: String) : Option<token_type> {
            match (str) {
                case "func" => Some(token_type.key_func)
                case "if" => Some(token_type.key_if)
                case "for" => Some(token_type.key_for)
                case "return" => Some(token_type.key_return)
                case "in" => Some(token_type.key_in)
                case _ => None
            }
        }

        func expect_identifier() {
            buffer.append(ch)
            while (next_char() && (ch.isLetter() || ch.isNumber() || ch == r'_')) {
                buffer.append(ch)
            }

            let t = if (let Some(kw) <- check_key_workd(buffer.toString())) {
                kw
            } else {
                token_type.identifier(buffer.toString())
            }
            tokens.add(token(t, lin, col - buffer.size, buffer.toString()))
        }
        func expect_number() {
            buffer.append(ch);
            while (next_char() && ch.isNumber()) {
                buffer.append(ch)
            }

            tokens.add(token(token_type.number(buffer.toString()), lin, col - buffer.size, buffer.toString()))
        }
        func expect_string() {
            let open = ch
            while (next_char() && ch != open) {
                buffer.append(ch);
            }
            next_char()
            tokens.add(token(token_type.string_lit(buffer.toString()), lin, col-buffer.size-2, "\"${buffer}\""))
        }
        func expect_sym() {
            buffer.append(ch)
            let s1 = check_sym1(buffer.toString())
            next_char()
            buffer.append(ch)
            let s2 = check_sym2(buffer.toString())

            match (s2) {
                case None => 
                    if (let Some(t) <- s1) {
                        tokens.add(token(t, lin, col-1, Rune(buffer.toString()[0]).toString()))
                        ()
                    } else {
                        tokens.add(token(token_type.Unrecongnized, lin, col-1, Rune(buffer.toString()[0]).toString()))
                        ()
                    }
                case Some(t) =>
                    match (t) {
                        case comment(_) =>
                            while (next_char() && ch != r'\n') {
                                buffer.append(ch)
                            }
                            tokens.add(token(comment(buffer.toString()), lin, col-buffer.size, buffer.toString()))
                        case _ => 
                            tokens.add(token(t, lin, col-2, buffer.toString()))
                    }
                    next_char()
                    ()
            }
        }


        if (! next_char()) {
            return tokens
        }
        while (! is_finish) {
            match (ch) {
                case '\"' | '\'' => 
                    expect_string()
                case ch where ch.isWhiteSpace() =>
                    next_char()
                case ch where ch.isLetter() =>
                    expect_identifier()
                case ch where ch.isNumber() =>
                    expect_number()
                case _ => 
                    expect_sym()
            }
            post_token()
        }

        return tokens
    }
}
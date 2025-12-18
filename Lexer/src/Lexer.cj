package Lexer

import std.collection.*
import std.unicode.*
import ir_structure.{token_type, token, check_key_workd, check_sym1, check_sym2}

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
                            if (ch == r'/') {
                                while (next_char() && ch != r'\n') {
                                    buffer.append(ch)
                                }
                            } else {
                                var pch = ch
                                while (next_char() && ! (pch == r'*' && ch == r'/')) {
                                    buffer.append(ch)
                                    pch = ch
                                }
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
                case '\n' =>
                    tokens.add(token(token_type.breakline, lin, col, "\\n"))
                    next_char()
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
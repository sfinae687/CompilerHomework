package ir_structure

public func binary_op_from_token(tk: token_type) : ?BinaryOpType {
    match (tk) {
        case op_eq => Assign

        case op_add => Add
        case op_sub => Sub
        case star => Mul
        case op_div => Div
        case op_mod => Mod

        case op_leq => LogicEq
        case op_neq => NotEq
        case land => LogicAnd
        case lor => LogicOr

        case lt => Lt
        case gt => Gt
        case le => Le
        case ge => Ge

        case _ => None
    }
}
public func unary_op_from_token(tk: token_type) : ?UnaryOpType {
    match (tk) {
        case op_add => Postive
        case op_sub => Negative
        case lnot => LogicNot
        case star => Dereference
        case and => AddressOf
        case _ => None
    }
}

public func check_additive_op_tok(tk: token_type) : ?token_type {
    match (tk) {
        case op_add | op_sub => tk 
        case _ => None
    }
}
public func check_multiplicative_op_tok(tk: token_type) : ?token_type {
    match (tk) {
        case star | op_div | op_mod => tk 
        case _ => None
    }
}

public func check_cmp_tok(tk: token_type) : ? token_type {
    match (tk) {
        case lt | gt | le | ge => tk 
        case _ => None
    }
}
public func check_logical_op_tok(tk: token_type) : ? token_type {
    match (tk) {
        case land | lor => tk 
        case _ => None
    }
}
public func check_logical_eq_tok(tk: token_type) : ?token_type {
    match (tk) {
        case op_leq | op_neq => tk 
        case _ => None
    }
}
public func check_assignment_op_tok(tk: token_type) : ?token_type {
    match (tk) {
        case op_eq => tk 
        case _ => None
    }
}

public let binary_experssion_layers = [
    check_multiplicative_op_tok,
    check_additive_op_tok,
    check_cmp_tok,
    check_logical_op_tok,
    check_logical_eq_tok,
    check_assignment_op_tok
]

public func binary_experssion_map(idx: Int) {
    { tk: token_type => 
        binary_experssion_layers[idx](tk).flatMap(binary_op_from_token)
    }
}

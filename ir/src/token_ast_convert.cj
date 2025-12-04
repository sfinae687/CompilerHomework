package ir_structure

public func binary_op_from_token(tk: token_type) : ?BinaryOpType {
    match (tk) {
        case op_add => Add
        case op_sub => Sub
        case op_mul => Mul
        case op_div => Div
        case op_leq => LogicEq
        case op_eq => Assign
        case _ => None
    }
}
public func unary_op_from_token(tk: token_type) : ?UnaryOpType {
    match (tk) {
        case op_add => Postive
        case op_sub => Negative
        case _ => None
    }
}

public func check_unary_op_tok(tk: token_type) : ?token_type {
    match (tk) {
        case op_add | op_sub => tk 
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
        case op_mul | op_div => tk 
        case _ => None
    }
}
public func check_logical_op_tok(tk: token_type) : ?token_type {
    match (tk) {
        case op_leq => tk 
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
    check_additive_op_tok,
    check_multiplicative_op_tok,
    check_logical_op_tok,
    check_assignment_op_tok
]

public func binary_experssion_map(idx: Int) {
    { tk: token_type => 
        binary_experssion_layers[idx](tk).flatMap(binary_op_from_token)
    }
}

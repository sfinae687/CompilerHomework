package ir_structure

import std.collection.*

public type word = UInt32
public type byte = UInt8

public enum MemoryDescriptor <: ToString{
    | FrameOffset(Int32)
    | Address(UInt32)

    public func toString() : String {
        match (this) {
            case FrameOffset(off) => "FrameOffset(${off})"
            case Address(addr) => "#${addr}"
            // case Label(lab) => "Label::${lab}"
        }
    }
}



public enum InstructionSize {
    | ByteSz
    | WordSz

    public func length() : UInt64 {
        match (this) {
            case ByteSz => 1
            case WordSz => 4
        }
    }
}

public enum instruction_address <: ToString{
    | address(UInt64)
    | label(String)

    public func toString() : String {
        match (this) {
            case address(addr) => "${addr}"
            case label(lab) => "Label::${lab}"
        }
    }
}

public enum StackCode {
    | load(MemoryDescriptor, InstructionSize)

    | loadi(byte)
    | loadiw(word)

    | store(MemoryDescriptor, InstructionSize)

    | add(InstructionSize)
    | sub(InstructionSize)
    | mult(InstructionSize)
    | div(InstructionSize)
    | mod(InstructionSize)

    | eq(InstructionSize)
    | neq(InstructionSize)

    | gt(InstructionSize)
    | ge(InstructionSize)
    | lt(InstructionSize)
    | le(InstructionSize)

    // 有符号扩展

    | sgt(InstructionSize)
    | sge(InstructionSize)
    | slt(InstructionSize)
    | sle(InstructionSize)

    | and(InstructionSize)
    | or(InstructionSize)
    | not(InstructionSize)

    | input(InstructionSize)
    | output(InstructionSize)

    | br(instruction_address)
    | brf(instruction_address)

    | halt
    | panic

    | call(instruction_address)
    | ret


    // 扩展命令

    | signed_expand
    | expand

    | load_frame_offset
    | load_stack_offset

    | indirect_load(InstructionSize)
    | indirect_store(InstructionSize)

    | stack_expand(word)
    | stack_shrink(word)

    // 调试特性

    | bounded_mark(MemoryDescriptor, word)
    | bounded_stack_expand(word)
    | bounded_stack_shrink(word)

    // 伪命令

    | label(String)
}

public func instruction_name(i: StackCode) : String {
    match (i) {
        case load(_, ByteSz) => "loadb"
        case load(_, WordSz) => "loadw"
        case loadi(_) => "loadi"
        case loadiw(_) => "loadiw"
        case store(_, ByteSz) => "storeb"
        case store(_, WordSz) => "storew"
        case add(ByteSz) => "addb"
        case add(WordSz) => "addw"
        case sub(ByteSz) => "subb"
        case sub(WordSz) => "subw"
        case mult(ByteSz) => "multb"
        case mult(WordSz) => "multw"
        case div(ByteSz) => "divb"
        case div(WordSz) => "divw"
        case mod(ByteSz) => "modb"
        case mod(WordSz) => "modw"
        case eq(ByteSz) => "eqb"
        case eq(WordSz) => "eqw"
        case neq(ByteSz) => "neqb"
        case neq(WordSz) => "neqw"
        case gt(ByteSz) => "gtb"
        case gt(WordSz) => "gtw"
        case ge(ByteSz) => "geb"
        case ge(WordSz) => "gew"
        case lt(ByteSz) => "ltb"
        case lt(WordSz) => "ltw"
        case le(ByteSz) => "leb"
        case le(WordSz) => "lew"
        case sgt(ByteSz) => "sgtb"
        case sgt(WordSz) => "sgtw"
        case sge(ByteSz) => "sgeb"
        case sge(WordSz) => "sgew"
        case slt(ByteSz) => "sltb"
        case slt(WordSz) => "sltw"
        case sle(ByteSz) => "sleb"
        case sle(WordSz) => "slew"
        case and(_) => "and"
        case or(_) => "or"
        case not(_) => "not"
        case input(ByteSz) => "inputb"
        case input(WordSz) => "inputw"
        case output(ByteSz) => "outputb"
        case output(WordSz) => "outputw"
        case br(_) => "br"
        case brf(_) => "brf"
        case halt => "halt"
        case panic => "panic"
        case call(_) => "call"
        case ret => "ret"

        case load_frame_offset => "load_frame_offset"
        case load_stack_offset => "load_stack_offset"

        case signed_expand => "signed_expand"
        case expand => "unsigned_expand"


        case indirect_load(ByteSz) => "indirect_loadb"
        case indirect_load(WordSz) => "indirect_loadw"
        case indirect_store(ByteSz) => "indirect_storeb"
        case indirect_store(WordSz) => "indirect_storew"

        case stack_expand(_) => "stack_expand"
        case stack_shrink(_) => "stack_shrink"

        case bounded_stack_expand(_) => "bounded_stack_expand"
        case bounded_stack_shrink(_) => "bounded_stack_shrink"
        case bounded_mark(_, _) => "bounded_mark"

        case label(l) => "${l}:"
    }
}

public func instruction_text(i: StackCode) : String {
    let nm = instruction_name(i)
    "${nm} " + match (i) {
        case load(md, _) => "${md}"
        case loadi(v) => "${v}"
        case loadiw(v) => "${v}"
        case store(md, _) => "${md}"
        case add(_) => ""
        case sub(_) => ""
        case mult(_) => ""
        case div(_) => ""
        case mod(_) => ""
        case eq(_) => ""
        case neq(_) => ""
        case gt(_) => ""
        case ge(_) => ""
        case lt(_) => ""
        case le(_) => ""
        case sgt(_) => ""
        case sge(_) => ""
        case slt(_) => ""
        case sle(_) => ""
        case and(_) => ""
        case or(_) => ""
        case not(_) => ""
        case input(_) => ""
        case output(_) => ""
        case br(addr) => "${addr}"
        case brf(addr) => "${addr}"
        case halt => ""
        case panic => ""
        case call(addr) => "${addr}"
        case ret => ""

        case load_frame_offset => ""
        case load_stack_offset => ""
        
        case expand => ""
        case signed_expand => ""

        case indirect_load(_) => ""
        case indirect_store(_) => ""
        case stack_expand(sz) => "${sz}"
        case stack_shrink(sz) => "${sz}"

        case bounded_stack_expand(sz) => "${sz}"
        case bounded_stack_shrink(sz) => "${sz}"
        case bounded_mark(md, sz) => "${md}, ${sz}"

        case label(_) => ""
    }
}

public func instruction_label_ref(i: StackCode) : ?String {
    match (i) {
        case br(label(lab)) => lab
        case brf(label(lab)) => lab
        case call(label(lab)) => lab
        case _ => None
    }
}
public func instruction_label_locate(adr: UInt64, i: StackCode) : StackCode {
    match (i) {
        case br(_) => br(address(adr))
        case brf(_) => brf(address(adr))
        case call(_) => call(address(adr))
        case _ => i
    }
}

public class StackCodeFragment <: ToString{
    public var instructions = ArrayList<StackCode>()

    public init() {
        
    }

    public func add_instruction(i: Collection<StackCode>, lab!: ?String = None) : Unit {
        if (let Some(v) <- lab) {
            instructions.add(label(v))
        }
        for (inst in i) {
            instructions.add(inst)
        }
    }
    public func add_instruction(i: StackCode, lab!: ?String = None) : Unit {
        if (let Some(v) <- lab) {
            instructions.add(label(v))
        }
        instructions.add(i)
    }

    public func append(oth: StackCodeFragment, lab! : ?String = None) {
        add_instruction(oth.instructions, lab: lab)
    }

    public func is_label_closed() : Bool {
        let labs = HashSet<String>()

        for (i in instructions) { 
            if (let label(v) <- i) {
                labs.add(v)
            }
        }

        for (i in instructions) {
            if (let Some(v) <- instruction_label_ref(i)) {
                if (! labs.contains(v)) {
                    return false
                }
            }
        }

        return true
    }

    public func link() {
        let labs = HashMap<String, UInt64>()

        var pc : UInt64 = 0
        for (i in instructions) {
            if (let label(v) <- i) {
                labs.add(v, pc)
            } else {
                pc = pc + 1
            }
        }

        let sz = instructions.size
        for (i in 0..sz) {
            let inst = instructions[i]
            if (let Some(lab) <- instruction_label_ref(inst)) {
                if (let Some(addr) <- labs.get(lab)) {
                    instructions[i] = instruction_label_locate(addr, inst)
                } else {
                    throw Exception("Unresolved label reference: ${lab}") 
                }
            }
        }

    }

    public func toString() : String {
        let sb = StringBuilder()
        for (inst in instructions) {
            sb.append("${instruction_text(inst)}\n")
        }
        return sb.toString()
    }
}
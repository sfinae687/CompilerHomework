package Parser

public class UnexeceptedType <: Exception{
    public init(e: String) {
        super("Unexecepted Type Encountered: ${e}")
    }
    public override func getClassName() : String {
        return "UnexpectedType"
    }
}
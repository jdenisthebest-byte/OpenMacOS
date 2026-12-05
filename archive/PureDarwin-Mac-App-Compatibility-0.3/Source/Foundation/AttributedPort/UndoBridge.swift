public import _FoundationCShims

extension NSUndoManager {
    public func registerUndo<T: AnyObject>(withTarget target: T,handler: @escaping (T)->Void) {
        pd_register_undo(self,target) { object in
            if let typed=object as? T { handler(typed) }
        }
    }
}

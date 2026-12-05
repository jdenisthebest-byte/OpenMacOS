#import "PDUndo.h"

@interface NSObject (PDSwiftUndo)
- (void)pd_performSwiftUndo:(PDUndoBlock)block;
@end
@implementation NSObject (PDSwiftUndo)
- (void)pd_performSwiftUndo:(PDUndoBlock)block { block(self); }
@end

@interface PDUndoProxy : NSObject { id _target; }
- (instancetype)initWithTarget:(id)target;
@end
@implementation PDUndoProxy
- (instancetype)initWithTarget:(id)target { if ((self=[super init])) _target=[target retain]; return self; }
- (void)pd_performSwiftUndo:(PDUndoBlock)block { block(_target); }
- (void)dealloc { [_target release]; [super dealloc]; }
@end

void pd_register_undo(NSUndoManager *undo,id target,PDUndoBlock block) {
    SEL operation=@selector(pd_performSwiftUndo:);
    if (![target respondsToSelector:operation]) target=[[[PDUndoProxy alloc] initWithTarget:target] autorelease];
    PDUndoBlock retained=[block copy];
    [undo registerUndoWithTarget:target selector:operation object:retained];
    [retained release];
}

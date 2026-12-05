#import <Foundation/NSUndoManager.h>
typedef void (^PDUndoBlock)(id _Nonnull target);
void pd_register_undo(NSUndoManager * _Nonnull undo,id _Nonnull target,PDUndoBlock _Nonnull block);

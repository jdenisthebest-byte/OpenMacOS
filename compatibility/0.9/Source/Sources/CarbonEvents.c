typedef struct OpaqueEventTargetRef *EventTargetRef;

extern EventTargetRef GetApplicationEventTarget(void);

EventTargetRef GetEventDispatcherTarget(void) {
    // PureDarwin dispatches keyboard events through its application event target.
    return GetApplicationEventTarget();
}

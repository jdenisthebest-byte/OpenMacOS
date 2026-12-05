// SPDX-License-Identifier: MIT
import PDAppIntents

// Swift caller of the same independently named C library ported to PureDarwin.
let focusHandler: pd_intent_handler = { arguments, count, context, state, result in
    guard pd_intent_is_cancelled(context) == 0 else { return PD_INTENT_CANCELLED }
    guard let state, let result else { return PD_INTENT_UNAVAILABLE }
    return "tab".withCString { tabName in
        guard let input = pd_intent_arg(arguments, count, tabName) else {
            return PD_INTENT_INVALID_ARGUMENT
        }
        let tab = input.pointee.data.integer
        state.assumingMemoryBound(to: Int64.self).pointee = tab
        result.pointee.type = PD_INTENT_INTEGER
        result.pointee.data.integer = tab
        return PD_INTENT_OK
    }
}

var sessionTab: Int64 = 0
let observedTab: Int64 = "terminal.focus".withCString { actionName in
    "tab".withCString { parameterName in
        var parameter = pd_intent_parameter()
        parameter.name = parameterName
        parameter.type = PD_INTENT_INTEGER
        parameter.required = 1
        parameter.minimum = 1
        parameter.maximum = 8
        var arg = pd_intent_argument()
        arg.name = parameterName
        arg.value.type = PD_INTENT_INTEGER
        arg.value.data.integer = 5
        return withUnsafeMutablePointer(to: &sessionTab) { session in
            withUnsafePointer(to: &parameter) { schema in
                var descriptor = pd_intent_descriptor()
                descriptor.id = actionName
                descriptor.parameters = schema
                descriptor.parameter_count = 1
                descriptor.result_kind = PD_INTENT_INTEGER
                descriptor.handler = focusHandler
                descriptor.state = UnsafeMutableRawPointer(session)
                return withUnsafePointer(to: &descriptor) { action in
                    var registry = pd_intent_registry(intents: action, count: 1)
                    var context = pd_intent_context()
                    var output = pd_intent_value()
                    context.foreground = 1
                    precondition(pd_intent_invoke(&registry, actionName, &arg, 1, &context, &output)
                        == PD_INTENT_PERMISSION_DENIED)
                    precondition(session.pointee == 0)
                    context.user_activated = 1
                    precondition(pd_intent_invoke(&registry, actionName, &arg, 1, &context, &output)
                        == PD_INTENT_OK)
                    precondition(output.type == PD_INTENT_INTEGER)
                    return output.data.integer
                }
            }
        }
    }
}
precondition(observedTab == 5 && sessionTab == observedTab)
print("PD_APPINTENTS_SWIFT_INTEROP_PASS")

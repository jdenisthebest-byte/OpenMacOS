import AppIntents

typealias Empty = IntentResultContainer<Never, Never, Never, Never>
typealias Result<T: _IntentValue> = IntentResultContainer<T, Never, Never, Never>

func check<Output: ReturnsValue>(_ result: Output, _ expected: Output.Value) where Output.Value: Equatable {
    precondition(result.value == expected)
}
func resolve<T: _IntentValue>(_ input: T) -> T where T.Specification.Output == T {
    T.defaultResolverSpecification.resolve(input)
}

let both: IntentModes = [.background, .foreground]
precondition(both.allowsExecution(isForeground: true) && both.allowsExecution(isForeground: false))
precondition(!IntentModes.foreground.allowsExecution(isForeground: false))
precondition(both.subtracting(.background) == .foreground)
precondition(Empty.result().value == nil)
check(Result<String>.result(value: "terminal café"), "terminal café")
check(Result<Int>.result(value: 73), 73)
check(Result<[Bool]>.result(value: [true, false]), [true, false])
check(Result<Int?>.result(value: 6), 6)
let nilPayload = Result<Int?>.result(value: nil).value
if case .some(.none) = nilPayload {} else { preconditionFailure("explicit nil conflated with no value") }
precondition(resolve("value") == "value")
print("PD_SWIFT_APPINTENTS_TYPED_RESULTS_PASS")

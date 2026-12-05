import Combine

final class Model: ObservableObject {
    @Published var title = "boot"
}

private func observableObjectFixture() {
    let model = Model()
    var changes = 0
    var values: [String] = []
    let object = model.objectWillChange.sink { changes += 1 }
    let property = model.$title.dropFirst().removeDuplicates().map { "tab: " + $0 }.sink { values.append($0) }
    model.title = "editor"
    model.title = "editor"
    model.title = "shell"
    precondition(changes == 3 && values == ["tab: editor", "tab: shell"])
    object.cancel()
    property.cancel()
    model.title = "ignored"
    precondition(changes == 3 && values.count == 2)
    print("PD_COMBINE_OBSERVABLE_OBJECT_PASS")
}

private func compositionFixture() {
    let a = PassthroughSubject<Int, Never>()
    let b = PassthroughSubject<String, Never>()
    var expected: [String] = []
    var finished = false
    let subscription = a.combineLatest(b).map { String($0.0) + $0.1 }
        .sink(receiveCompletion: { _ in finished = true }, receiveValue: { expected.append($0) })
    a.send(1)
    a.send(2)
    precondition(expected.isEmpty)
    b.send("x")
    a.send(3)
    b.send("y")
    a.send(completion: .finished)
    precondition(!finished)
    b.send("z")
    b.send(completion: .finished)
    precondition(expected == ["2x", "3x", "3y", "3z"] && finished)
    subscription.cancel()

    let x = PassthroughSubject<Int, Never>()
    let y = PassthroughSubject<Int, Never>()
    var values: [Int] = []
    let merged = Publishers.MergeMany([x, y])
        .handleEvents(receiveCancel: { values.append(999) })
        .scan(0, +)
        .sink { values.append($0) }
    x.send(1)
    y.send(2)
    x.send(4)
    precondition(values == [1, 3, 7])
    merged.cancel()
    y.send(8)
    precondition(values == [1, 3, 7, 999])
    print("PD_COMBINE_COMPOSITION_PASS")
}

@main private struct GuestProbe {
    static func main() async {
        observableObjectFixture()
        compositionFixture()
        var values = [7, 8].publisher.values.makeAsyncIterator()
        let first = await values.next()
        let second = await values.next()
        let end = await values.next()
        precondition(first == 7 && second == 8 && end == nil)
        print("PD_COMBINE_ASYNC_VALUES_PASS")
    }
}

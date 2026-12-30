// ./scripts/demo.sh focus-move
extension Demo {
    func focusMove() async throws {
        try await beat(40)
        try await beat(75, .focus)
        try await beat(85, .focus, .focus(.east))
        try await beat(85, .focus, .focus(.west))
        try await beat(65, .move)
        try await beat(105, .move, .move(.east))
        try await beat(105, .move, .move(.west))
        try await beat(50, .focus)
        try await beat(25)
    }
}

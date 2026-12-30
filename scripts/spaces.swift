// ./scripts/demo.sh spaces
extension Demo {
    func spaces() async throws {
        // One window per Space. Switch both ways, then bring the preview along.
        try await beat(40)
        try await beat(75, .focus)
        try await beat(75, .spaces)
        try await beat(115, .spaces, .focus(.east))
        try await beat(110, .spaces, .focus(.west))
        try await beat(80, .moveToSpace)
        try await beat(135, .moveToSpace, .move(.east))
        try await beat(120, .moveToSpace, .move(.west))
        try await beat(45, .spaces)
        try await beat(40, .focus)
        try await beat(25)
    }
}

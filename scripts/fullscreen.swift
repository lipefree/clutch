// ./scripts/demo.sh fullscreen
extension Demo {
    func fullscreen() async throws {
        try await beat(40)
        try await beat(75, .focus)
        try await beat(125, .focus, .toggleFullscreen)
        try await beat(115, .focus, .focus(.west))
        try await beat(105, .focus, .focus(.east))
        try await beat(110, .focus, .toggleFullscreen)
        try await beat(55, .focus)
        try await beat(25)
    }
}

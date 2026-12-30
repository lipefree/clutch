// ./scripts/demo.sh resize
extension Demo {
    func resize() async throws {
        try await beat(40)
        try await beat(65, .focus)
        try await beat(70, .resize)
        try await beat(110, .resize, .focus(.east), times: 4)
        try await beat(145, .resize, .focus(.west), times: 8)
        try await beat(105, .resize, .focus(.east), times: 4)
        try await beat(50, .focus)
        try await beat(25)
    }
}

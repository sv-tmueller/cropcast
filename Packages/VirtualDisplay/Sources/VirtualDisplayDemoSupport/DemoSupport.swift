/// Command-line options of `vdisplay-demo`.
public struct DemoOptions: Equatable, Sendable {
    /// How long each cycle keeps the display up.
    public var seconds: Int
    /// How many start/stop cycles to run in one process.
    public var cycles: Int
    /// Pixel size of the virtual display. Only the syntax is checked here;
    /// the library decides whether the size is usable.
    public var width: Int
    public var height: Int

    public init(seconds: Int = 10, cycles: Int = 1, width: Int = 2560, height: Int = 1440) {
        self.seconds = seconds
        self.cycles = cycles
        self.width = width
        self.height = height
    }

    /// Parses `[--seconds N] [--cycles N] [--size WxH]` (positive integers,
    /// each flag at most once, any order). Returns nil for anything else.
    public static func parse(_ args: [String]) -> DemoOptions? {
        var options = DemoOptions()
        var seen = Set<String>()
        var index = 0
        while index < args.count {
            let flag = args[index]
            guard flag == "--seconds" || flag == "--cycles" || flag == "--size",
                seen.insert(flag).inserted, index + 1 < args.count
            else { return nil }
            let argument = args[index + 1]
            if flag == "--size" {
                guard let size = parseSize(argument) else { return nil }
                options.width = size.width
                options.height = size.height
            } else {
                guard let value = Int(argument), value > 0 else { return nil }
                if flag == "--seconds" { options.seconds = value } else { options.cycles = value }
            }
            index += 2
        }
        return options
    }

    /// Parses `WxH` with two positive integers and a lowercase `x`.
    static func parseSize(_ text: String) -> (width: Int, height: Int)? {
        let parts = text.split(separator: "x", omittingEmptySubsequences: false)
        guard parts.count == 2, let width = Int(parts[0]), let height = Int(parts[1]),
            width > 0, height > 0
        else { return nil }
        return (width, height)
    }
}

/// Active display counts around one start/stop cycle.
public struct CycleResult: Equatable, Sendable {
    public var before: Int
    public var during: Int
    public var after: Int

    public init(before: Int, during: Int, after: Int) {
        self.before = before
        self.during = during
        self.after = after
    }

    /// True only for N -> N+1 -> N.
    public var isOK: Bool { during == before + 1 && after == before }
}

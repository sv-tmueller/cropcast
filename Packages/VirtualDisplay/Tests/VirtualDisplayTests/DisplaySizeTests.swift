import Testing

@testable import VirtualDisplay

struct DisplaySizeTests {
    @Test func defaultSizeIs2560x1440() {
        #expect(VirtualDisplaySize.defaultWidth == 2560)
        #expect(VirtualDisplaySize.defaultHeight == 1440)
    }

    @Test(arguments: [
        (2560, 1440), (1920, 1440), (2000, 1100), (360, 360), (360, 1440), (16384, 16384),
    ])
    func acceptsEvenSizesOfAtLeast360PerSide(width: Int, height: Int) {
        #expect(VirtualDisplaySize.validate(width: width, height: height) == nil)
    }

    @Test(arguments: [
        (1921, 1440), (1920, 1441), (359, 360), (360, 358), (0, 0), (-2560, 1440), (2560, -1440),
        (358, 1440), (1920, 100), (16386, 1440), (1440, 16386),
    ])
    func rejectsOddSmallOrHugeSizes(width: Int, height: Int) {
        #expect(
            VirtualDisplaySize.validate(width: width, height: height)
                == .invalidSize(width: width, height: height))
    }

    @Test func defaultSizeKeeps597x336Millimeters() {
        let mm = VirtualDisplaySize.millimeters(
            width: VirtualDisplaySize.defaultWidth, height: VirtualDisplaySize.defaultHeight)
        #expect(mm.width == 597)
        #expect(mm.height == 336)
    }

    @Test func millimetersKeepTheSamePixelDensityOnBothAxes() {
        let mm = VirtualDisplaySize.millimeters(width: 1920, height: 1440)
        #expect(mm.width == 448)  // 1920 * 597 / 2560 = 447.75
        #expect(mm.height == 336)  // 1440 * 597 / 2560 = 335.8
    }

    @Test func invalidSizeErrorNamesTheSizeAndTheRule() {
        let message = VirtualDisplayError.invalidSize(width: 1921, height: 100).errorDescription ?? ""
        #expect(message.contains("1921x100"))
        #expect(message.contains("360"))
        #expect(message.contains("even"))
    }
}

/// These tests inject bogus class names: if validation did not run first, the
/// shim would answer `.apiUnavailable` instead of `.invalidSize`.
@MainActor
struct StartSizeValidationTests {
    private let bogus = ShimClassNames(display: "Nope", descriptor: "Nope", mode: "Nope", settings: "Nope")

    @Test(arguments: [(1921, 1440), (1920, 100), (0, 0), (-4, 400)])
    func invalidSizeIsRejectedBeforeTheShimIsCreated(width: Int, height: Int) async {
        do {
            _ = try await VirtualDisplay.start(width: width, height: height, classNames: bogus)
            Issue.record("start() unexpectedly succeeded")
        } catch {
            #expect(error == .invalidSize(width: width, height: height))
        }
    }

    @Test func validSizeReachesTheShim() async {
        do {
            _ = try await VirtualDisplay.start(width: 1920, height: 1440, classNames: bogus)
            Issue.record("start() unexpectedly succeeded")
        } catch {
            guard case .apiUnavailable = error else {
                Issue.record("expected .apiUnavailable, got \(error)")
                return
            }
        }
    }
}

import SwiftUI

/// ★★★★★ × PARADOX™, drawn from the logo's own outlines.
struct MarkView: View {
    var width: CGFloat = 150
    /// Each change plays the five stars once, left to right, as the website does.
    var twinkle = 0
    @State private var ticks = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image("Mark")
            .renderingMode(.template)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: width)
            .foregroundStyle(Ink.head)
            // The mark is not redrawn: the stars are dimmed through a mask over the picture.
            .keyframeAnimator(initialValue: 0.0, trigger: reduceMotion ? 0 : twinkle) { view, time in
                view.mask { StarMask(time: time) }
            } keyframes: { _ in
                KeyframeTrack { LinearKeyframe(Twinkle.length, duration: Twinkle.length) }
            }
            // A tick under the finger as each star goes.
            .sensoryFeedback(.selection, trigger: ticks)
            .onChange(of: twinkle) {
                guard !reduceMotion else { return }
                Task {
                    for _ in 0..<Twinkle.count {
                        ticks += 1
                        try? await Task.sleep(for: .seconds(Twinkle.stagger))
                    }
                }
            }
            .accessibilityLabel("Five stars times PARADOX")
    }
}

/// The website's twinkle (`.m-stars`, `@keyframes twinkle`), played once: each
/// star dims and comes back, one after the other from the left.
nonisolated enum Twinkle {
    static let count = 5
    /// How far a star dims.
    static let low = 0.35
    /// Seconds to dim, and the same again to come back (8% of the site's 6s loop).
    static let dip = 0.48
    /// Seconds between one star starting and the next.
    static let stagger = 0.18
    static var length: Double { stagger * Double(count - 1) + dip * 2 }

    // Where the stars sit in mark.svg (viewBox 430.30 497.10 612.90 212.90):
    // five cells 100 wide from x 430.85, above the wordmark.
    static let first = (430.85 - 430.30) / 612.90
    static let step = 100.0 / 612.90
    static let band = 0.5
    /// The stars alone are this much of the mark's width and height.
    static var rowWidth: Double { first + step * Double(count) }
    static let rowHeight = (593.5 - 497.10) / 212.90
    static let markAspect = 212.90 / 612.90

    /// The part of the mark holding one star.
    static func cell(_ star: Int, in size: CGSize) -> CGRect {
        CGRect(x: (first + step * Double(star)) * size.width, y: 0, width: step * size.width, height: band * size.height)
    }

    /// How much of a star shows, `time` seconds into the twinkle.
    static func opacity(star: Int, at time: Double) -> Double {
        let local = time - stagger * Double(star)
        guard local > 0, local < dip * 2 else { return 1 }
        let part = local < dip ? local / dip : 2 - local / dip      // 0 → 1 → 0
        let eased = part * part * (3 - 2 * part)                    // ease in and out
        return 1 - (1 - low) * eased
    }
}

/// Shows all of the mark, each star as much as the twinkle says at this moment.
private struct StarMask: View {
    let time: Double

    var body: some View {
        Canvas { context, size in
            var rest = Path(CGRect(origin: .zero, size: size))
            for star in 0..<Twinkle.count {
                let cell = Twinkle.cell(star, in: size)
                rest.addRect(cell)
                context.fill(Path(cell), with: .color(.black.opacity(Twinkle.opacity(star: star, at: time))))
            }
            context.fill(rest, with: .color(.black), style: FillStyle(eoFill: true))
        }
    }
}

/// The five stars alone: the mark itself, shown down to its stars.
struct StarsRow: View {
    var width: CGFloat = 84
    var twinkle = 0

    var body: some View {
        let mark = width / Twinkle.rowWidth
        MarkView(width: mark, twinkle: twinkle)
            .frame(width: width, height: mark * Twinkle.markAspect * Twinkle.rowHeight, alignment: .topLeading)
            .clipped()
            .accessibilityHidden(true)
    }
}

/// One of the mark's own stars, by itself: the mark shown down to its first star, never a redrawing.
struct MarkStar: View {
    var size: CGFloat = 10
    var color: Color = Ink.head

    var body: some View {
        let mark = size / Twinkle.step
        Image("Mark")
            .renderingMode(.template)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: mark)
            .foregroundStyle(color)
            .offset(x: -Twinkle.first * mark)
            .frame(width: size, height: mark * Twinkle.markAspect * Twinkle.rowHeight, alignment: .topLeading)
            .clipped()
            .accessibilityHidden(true)
    }
}

/// The app's "working" sign, in place of the system's spinner: the five stars
/// come in one after another around a circle until the circle is complete, then
/// the ring turns a star's place at a time, each step landing with a hit stop.
/// With Reduce Motion the five simply stand in their ring.
struct StarSpinner: View {
    /// The ring's width.
    var size: CGFloat = 24
    var color: Color = Ink.head
    @State private var began = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Seconds between one star arriving and the next, and for each to fade in.
    nonisolated static let arrival = 0.11
    nonisolated static let fade = 0.16
    /// One step of the ring: it turns, then holds.
    nonisolated static let step = 0.36
    nonisolated static let moving = 0.55

    /// How much of star `index` shows, `time` seconds in.
    nonisolated static func shown(_ index: Int, at time: Double) -> Double {
        min(1, max(0, (time - Double(index) * arrival) / fade))
    }

    /// How far the ring has turned, in degrees: nothing until the circle is complete, then
    /// 72° at a time, easing into each place and resting there.
    nonisolated static func turned(at time: Double) -> Double {
        let start = Double(Twinkle.count - 1) * arrival + fade
        guard time > start else { return 0 }
        let phase = (time - start) / step
        let whole = phase.rounded(.down)
        let part = min(1, (phase - whole) / moving)
        return (whole + part * part * (3 - 2 * part)) * 72
    }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 60 : timeline.date.timeIntervalSince(began)
            let star = size * 0.36
            let radius = (size - star) / 2
            ZStack {
                ForEach(0..<Twinkle.count, id: \.self) { index in
                    // The first at twelve o'clock, the rest clockwise; each points outward,
                    // so the ring looks the same at every resting place.
                    let angle = Double(index) * 72
                    MarkStar(size: star, color: color)
                        .rotationEffect(.degrees(angle))
                        .offset(x: sin(angle * .pi / 180) * radius, y: -cos(angle * .pi / 180) * radius)
                        .opacity(Self.shown(index, at: time))
                }
            }
            .rotationEffect(.degrees(reduceMotion ? 0 : Self.turned(at: time)))
            .frame(width: size, height: size)
        }
        .onAppear { began = .now }
        .accessibilityElement()
        .accessibilityLabel("Working")
    }
}

/// Pull to refresh. While it works, the five stars turn in their ring where the
/// system's spinner would be; when it is done they line up, twinkle once left to
/// right, and go. For pages without the mark.
struct RefreshStars: ViewModifier {
    let action: @MainActor () async -> Void
    @State private var working = false
    @State private var done = 0
    @State private var showing = false
    /// Goes up once the stars are on screen, which is what sets them off.
    @State private var play = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .refreshable { @MainActor in
                withAnimation(.snappy(duration: 0.2)) { working = true }
                await action()
                working = false
                done += 1
            }
            .overlay(alignment: .top) {
                if working || showing {
                    Group {
                        if working {
                            StarSpinner(size: 30)
                        } else {
                            StarsRow(twinkle: play)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Ink.surface2, in: Capsule())
                    .overlay(Capsule().strokeBorder(Ink.line, lineWidth: 1))
                    .padding(.top, 6)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.8, anchor: .top).combined(with: .opacity))
                    .allowsHitTesting(false)
                }
            }
            .sensoryFeedback(.success, trigger: done)
            .onChange(of: done) {
                Task {
                    withAnimation(.snappy(duration: 0.22)) { showing = true }
                    try? await Task.sleep(for: .seconds(0.3))
                    play += 1
                    try? await Task.sleep(for: .seconds(Twinkle.length + 0.35))
                    withAnimation(.easeOut(duration: 0.3)) { showing = false }
                }
            }
    }
}

/// The Focus site's heading: large, white, with a white line under it.
struct Heading: View {
    let title: String
    var detail: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(Face.at(34, .semibold))
                    .tracking(-0.8)
                    .foregroundStyle(Ink.head)
                Spacer(minLength: 8)
                if !detail.isEmpty {
                    Text(detail)
                        .font(Face.style(.subheadline))
                        .foregroundStyle(Ink.muted)
                        .monospacedDigit()
                }
            }
            Rectangle()
                .fill(Ink.head)
                .frame(height: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Ink.edge, lineWidth: 1) }
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String = ""

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            // The Focus site's eyebrow: small, upper case, tracked out.
            Text(title)
                .font(Face.at(12, .semibold))
                .textCase(.uppercase)
                .tracking(0.9)
            Spacer(minLength: 8)
            if !trailing.isEmpty {
                Text(trailing)
                    .font(Face.at(12, .medium))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
        .foregroundStyle(Ink.muted)
        .padding(.horizontal, 4)
        .accessibilityAddTraits(.isHeader)
    }
}

struct Hairline: View {
    var inset: CGFloat = 14

    var body: some View {
        Rectangle()
            .fill(Ink.line)
            .frame(height: 1)
            .padding(.leading, inset)
    }
}

struct Pill: View {
    let text: String
    var color: Color = Ink.muted

    var body: some View {
        Text(text)
            .font(Face.style(.caption, .semibold))
            .monospacedDigit()
            .lineLimit(1)
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.16), in: Capsule())
    }
}

/// Up or down against the period before.
struct ChangePill: View {
    let change: Double?

    var body: some View {
        if let change {
            let up = change >= 0
            Pill(text: "\(up ? "▲" : "▼") \(abs(change).formatted(.percent.precision(.fractionLength(0))))",
                 color: up ? Ink.ok : Ink.hazard)
        }
    }
}

/// A company's mark in the shape of an app icon. The art is a full square;
/// the corners are cut here, in iOS's own proportion.
struct LogoTile: View {
    let name: String
    var size: CGFloat = 32

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
        Image(name)
            .renderingMode(.original)
            .resizable()
            .interpolation(.high)
            .aspectRatio(1, contentMode: .fit)
            .frame(width: size, height: size)
            .clipShape(shape)
            .overlay { shape.strokeBorder(Ink.line, lineWidth: 1) }
            .accessibilityHidden(true)
    }
}

/// A row with a title, a line under it, and something on the right.
struct InfoRow<Trailing: View>: View {
    /// A company's tile, drawn instead of the symbol when set.
    var logo: String = ""
    var symbol: String = ""
    var symbolColor: Color = Ink.muted
    let title: String
    var detail: String = ""
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            if !logo.isEmpty {
                LogoTile(name: logo)
            } else if !symbol.isEmpty {
                Image(systemName: symbol)
                    .font(Face.at(15, .semibold))
                    .foregroundStyle(symbolColor)
                    .frame(width: 32, height: 32)
                    .background(Ink.surface2, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(Ink.body)
                    .lineLimit(1)
                if !detail.isEmpty {
                    Text(detail)
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.muted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}

/// The one white button on a screen. On the Focus site, solid white is the reward.
struct WhiteButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Face.style(.headline))
            .foregroundStyle(Ink.buttonInk)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Ink.button, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.35)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Face.style(.subheadline, .semibold))
            .foregroundStyle(Ink.body)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(Ink.surface2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The round tick used on every Focus line. Ticking lands with hit stop:
/// it swells, freezes for a few frames at full size, then settles.
struct Tick: View {
    let done: Bool
    var color: Color = Ink.head
    var size: CGFloat = 24
    @State private var hits = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(done ? Color.clear : Ink.idle, lineWidth: 1.5)
            if done {
                Circle().fill(color)
                Image(systemName: "checkmark")
                    .font(Face.at(size * 0.46, .bold))
                    .foregroundStyle(Ink.onHead)
            }
        }
        .frame(width: size, height: size)
        .keyframeAnimator(initialValue: CGFloat(1), trigger: hits) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(1.42, duration: 0.06)
                LinearKeyframe(1.42, duration: 0.10)
                SpringKeyframe(1.0, duration: 0.32, spring: .bouncy)
            }
        }
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
        .onChange(of: done) { _, landed in
            if landed, !reduceMotion { hits += 1 }
        }
    }
}

/// A thin bar of how much of a project is done.
struct Meter: View {
    let done: Int
    let total: Int
    var color: Color = Ink.head

    var body: some View {
        GeometryReader { proxy in
            let fraction = total > 0 ? CGFloat(done) / CGFloat(total) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(Ink.surface2)
                Capsule().fill(color).frame(width: max(0, proxy.size.width * fraction))
            }
        }
        .frame(height: 5)
        .accessibilityLabel("\(done) of \(total) done")
    }
}

/// No figures yet: says so, and how they come. Nothing is ever made up to fill the space.
struct NoFigures: View {
    let connect: () -> Void
    @Environment(MoneyStore.self) private var money

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(money.loading ? "Reading Stripe" : "No figures yet")
                        .font(Face.style(.headline))
                        .foregroundStyle(Ink.head)
                    Text(money.loading ? "Asking the dashboard's server." : "Stripe isn't connected to the dashboard's server. Once it is, they arrive here by themselves.")
                        .font(Face.style(.subheadline))
                        .foregroundStyle(Ink.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !money.loading {
                    Button("Connect on this \(Device.name) only", action: connect)
                        .buttonStyle(QuietButtonStyle())
                        .frame(maxWidth: 320)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension View {
    /// Every screen sits on black with the same gutters.
    /// A page's gutters. On iPad the page keeps a readable width, centred; on iPhone the cap is never reached.
    func page(width: CGFloat = Wide.column) -> some View {
        self
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
            .frame(maxWidth: width, alignment: .leading)
            .frame(maxWidth: .infinity)
    }
}

extension Animation {
    /// The Focus site's one curve: quick off the mark, soft landing.
    static let paradox = Animation.timingCurve(0.5, 0, 0, 0.75, duration: 0.33)
}

/// A figure set the way the Focus site sets numbers: medium weight, tracked in,
/// ticking from one value to the next instead of jumping.
struct Figure: ViewModifier {
    let size: CGFloat
    let value: Double

    func body(content: Content) -> some View {
        content
            .font(Face.at(size, .medium))
            .tracking(-size * 0.025)
            .monospacedDigit()
            .contentTransition(.numericText(value: value))
            .animation(.paradox, value: value)
    }
}

/// Cards rise into place, one after another, the first time the screen shows.
struct Rise: ViewModifier {
    let step: Int
    /// Once per launch: coming back to a tab shouldn't replay it.
    static var played = false
    @State private var shown = Rise.played
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 16)
            .onAppear {
                guard !shown else { return }
                withAnimation(.timingCurve(0.5, 0, 0, 0.75, duration: 0.6).delay(Double(step) * 0.08)) { shown = true }
                Task {
                    try? await Task.sleep(for: .seconds(1))
                    Rise.played = true
                }
            }
    }
}

/// The Focus lens's "hunt then lock", on the mark: it pulls in, snaps out,
/// holds a squash for a beat (hit stop), and settles. Once per launch, and on a tap.
struct Hunt: ViewModifier {
    static var played = false
    /// Each tap on the mark plays it again.
    var taps = 0
    @State private var beat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: CGSize(width: 1, height: 1), trigger: beat) { view, scale in
                view.scaleEffect(x: scale.width, y: scale.height, anchor: .leading)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(CGSize(width: 0.94, height: 0.94), duration: 0.18)
                    LinearKeyframe(CGSize(width: 1.04, height: 0.97), duration: 0.07)
                    LinearKeyframe(CGSize(width: 1.04, height: 0.97), duration: 0.09)
                    SpringKeyframe(CGSize(width: 1, height: 1), duration: 0.4, spring: .bouncy)
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: beat)
            .onChange(of: taps) {
                if !reduceMotion { beat += 1 }
            }
            .onAppear {
                guard !Hunt.played, !reduceMotion else { return }
                Hunt.played = true
                Task {
                    try? await Task.sleep(for: .milliseconds(250))
                    beat += 1
                }
            }
    }
}

/// The ground colour runs up under the clock and fades out just below it, so
/// what scrolls up never collides with the status bar.
struct StatusBarFade: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            VStack(spacing: 0) {
                Ink.ground
                    .frame(height: 0)
                    .background(Ink.ground.ignoresSafeArea(edges: .top))
                LinearGradient(colors: [Ink.ground, Ink.ground.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 14)
            }
            .allowsHitTesting(false)
        }
    }
}

extension View {
    func statusBarFade() -> some View { modifier(StatusBarFade()) }
    func figure(_ size: CGFloat, value: Double) -> some View { modifier(Figure(size: size, value: value)) }
    func rise(_ step: Int) -> some View { modifier(Rise(step: step)) }
    func hunt(_ taps: Int = 0) -> some View { modifier(Hunt(taps: taps)) }
    func refreshStars(_ action: @escaping @MainActor () async -> Void) -> some View { modifier(RefreshStars(action: action)) }
}

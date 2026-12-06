import SwiftUI
import Combine
import AppKit

enum Phase: String {
    case focus = "FOCUS"
    case shortBreak = "SHORT BREAK"
    case longBreak = "LONG BREAK"

    var color: Color {
        switch self {
        case .focus: return .blue
        case .shortBreak: return .green
        case .longBreak: return .purple
        }
    }

    var message: String {
        switch self {
        case .focus: return "Stay focused"
        case .shortBreak: return "Take a break"
        case .longBreak: return "Time to recharge"
        }
    }
}


class MenuBarController: NSObject {
    static let shared = MenuBarController()

    private var item: NSStatusItem?
    private let menu = NSMenu()
    private let info = NSMenuItem()

    var toggle: (() -> Void)?
    var skip: (() -> Void)?
    var reset: (() -> Void)?

    func setup() {
        guard item == nil else { return }

        let status = NSStatusBar.system.statusItem(
            withLength: NSStatusItem.variableLength
        )
        item = status
        menu.autoenablesItems = false

        info.isEnabled = false
        menu.addItem(info)
        menu.addItem(.separator())

        add("Open Focus Timer", #selector(openWindow))
        add("Pause / Resume", #selector(toggleAction))
        add("Skip phase", #selector(skipAction))
        add("Reset", #selector(resetAction))

        menu.addItem(.separator())
        add("Quit Focus Timer", #selector(quit))

        status.menu = menu
    }

    private func add(_ title: String, _ action: Selector) {
        let entry = NSMenuItem(
            title: title,
            action: action,
            keyEquivalent: ""
        )
        entry.target = self
        menu.addItem(entry)
    }

    func update(
        remaining: Int,
        phase: Phase,
        completed: Int,
        total: Int,
        running: Bool
    ) {
        setup()

        let time = String(
            format: "%02d:%02d",
            remaining / 60,
            remaining % 60
        )

        let symbol = phase == .focus
            ? "timer"
            : "cup.and.saucer"

        item?.button?.image = NSImage(
            systemSymbolName: symbol,
            accessibilityDescription: phase.rawValue
        )

        item?.button?.imagePosition = .imageLeft
        item?.button?.title = running
            ? " " + time
            : " " + time + " Ⅱ"

        info.title = phase.rawValue
            + " · " + String(completed)
            + "/" + String(total)
    }

    @objc func openWindow() {
        NSApp.activate(ignoringOtherApps: true)

        NSApp.windows.first(where: {
            $0.title == "Focus Timer"
        })?.makeKeyAndOrderFront(nil)
    }

    @objc func toggleAction() { toggle?() }
    @objc func skipAction() { skip?() }
    @objc func resetAction() { reset?() }
    @objc func quit() { NSApp.terminate(nil) }
}

class FocusWindowDelegate: NSObject, NSWindowDelegate {
    static let shared = FocusWindowDelegate()

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }
}

struct ContentView: View {
    @State private var focusMinutes = 15
    @State private var shortMinutes = 5
    @State private var longMinutes = 15
    @State private var totalSessions = 4

    @State private var completed = 0
    @State private var phase: Phase = .focus
    @State private var remaining = 900
    @State private var running = false
    @State private var deadline = Date()
    @State private var autoStart = true
    @State private var alwaysOnTop = false
    @State private var showSettings = false

    let timer = Timer.publish(
        every: 0.2, on: .main, in: .common
    ).autoconnect()

    var duration: Int {
        switch phase {
        case .focus: return focusMinutes * 60
        case .shortBreak: return shortMinutes * 60
        case .longBreak: return longMinutes * 60
        }
    }

    var body: some View {
        VStack(spacing: 22) {
            HStack {
                Text("FOCUS TIMER")
                    .font(.caption)
                    .tracking(3)
                    .foregroundColor(.secondary)

                Spacer()

                Button {
                    showSettings.toggle()
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.plain)
            }

            Text(phase.rawValue)
                .font(.headline)
                .tracking(3)
                .foregroundColor(phase.color)

            ZStack {
                Circle()
                    .stroke(
                        phase.color.opacity(0.12),
                        lineWidth: 8
                    )

                Circle()
                    .trim(
                        from: 0,
                        to: min(1, Double(remaining) / Double(duration))
                    )
                    .stroke(
                        phase.color,
                        style: StrokeStyle(
                            lineWidth: 8,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.2), value: remaining)

                VStack(spacing: 8) {
                    Text(String(
                        format: "%02d:%02d",
                        remaining / 60,
                        remaining % 60
                    ))
                    .font(.system(
                        size: 52,
                        weight: .light,
                        design: .monospaced
                    ))

                    Text(phase.message)
                        .foregroundColor(.secondary)
                }
            }
            .frame(width: 230, height: 230)

            HStack(spacing: 10) {
                ForEach(0..<totalSessions, id: \.self) { i in
                    Circle()
                        .fill(
                            i < completed
                            ? Color.blue
                            : Color.gray.opacity(0.2)
                        )
                        .frame(width: 10, height: 10)
                }
            }

            Text("Completed: \(completed) / \(totalSessions)")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack(spacing: 12) {
                Button(running ? "Pause" : "Start") {
                    toggleTimer()
                }
                .buttonStyle(.borderedProminent)
                .tint(phase.color)
                .controlSize(.large)

                Button("Reset") {
                    reset()
                }
                .controlSize(.large)

                Button("Skip") {
                    nextPhase()
                }
                .controlSize(.large)
            }

            Text(nextLabel)
                .font(.caption)
                .foregroundColor(.secondary)

            Toggle("Always on top", isOn: $alwaysOnTop)
                .toggleStyle(.switch)
                .onChange(of: alwaysOnTop) { value in
                    NSApp.windows.first(where: {
                        $0.title == "Focus Timer"
                    })?.level = value ? .floating : .normal
                }

            if showSettings {
                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Stepper(
                        "Focus: \(focusMinutes) min",
                        value: $focusMinutes,
                        in: 1...120
                    )

                    Stepper(
                        "Short break: \(shortMinutes) min",
                        value: $shortMinutes,
                        in: 1...60
                    )

                    Stepper(
                        "Long break: \(longMinutes) min",
                        value: $longMinutes,
                        in: 1...60
                    )

                    Stepper(
                        "Sessions: \(totalSessions)",
                        value: $totalSessions,
                        in: 1...10
                    )

                    Toggle("Auto-start next phase", isOn: $autoStart)

                    Button("Apply & Reset") {
                        reset()
                        showSettings = false
                    }
                    .buttonStyle(.borderedProminent)
                }
                .disabled(running)
            }
        }
        .padding(28)
        .frame(width: 380)
        
        .onAppear {
            let bar = MenuBarController.shared
            bar.setup()
            bar.toggle = { toggleTimer() }
            bar.skip = { nextPhase() }
            bar.reset = { reset() }

            DispatchQueue.main.async {
                NSApp.windows.first(where: {
                    $0.title == "Focus Timer"
                })?.delegate = FocusWindowDelegate.shared
            }
        }
        .onReceive(timer) { _ in
            MenuBarController.shared.update(
                remaining: remaining,
                phase: phase,
                completed: completed,
                total: totalSessions,
                running: running
            )

            guard running else { return }

            remaining = max(
                0,
                Int(ceil(deadline.timeIntervalSinceNow))
            )

            if remaining == 0 {
                NSSound.beep()
                nextPhase()
            }
        }
    }

    var nextLabel: String {
        switch phase {
        case .focus:
            return completed + 1 >= totalSessions
                ? "Next: Long break (\(longMinutes)m)"
                : "Next: Short break (\(shortMinutes)m)"
        case .shortBreak, .longBreak:
            return "Next: Focus (\(focusMinutes)m)"
        }
    }

    func toggleTimer() {
        if running {
            remaining = max(
                0,
                Int(ceil(deadline.timeIntervalSinceNow))
            )
            running = false
        } else {
            if remaining == 0 {
                remaining = duration
            }

            deadline = Date().addingTimeInterval(
                Double(remaining)
            )
            running = true
        }
    }

    func nextPhase() {
        running = false

        switch phase {
        case .focus:
            completed += 1
            phase = completed >= totalSessions
                ? .longBreak
                : .shortBreak

        case .shortBreak:
            phase = .focus

        case .longBreak:
            completed = 0
            phase = .focus
        }

        remaining = duration

        if autoStart {
            deadline = Date().addingTimeInterval(
                Double(remaining)
            )
            running = true
        }
    }

    func reset() {
        running = false
        completed = 0
        phase = .focus
        remaining = focusMinutes * 60
    }
}

@main
struct FocusTimerApp: App {
    var body: some Scene {
        WindowGroup("Focus Timer") {
            ContentView()
        }
        .windowResizability(.contentSize)
    }
}

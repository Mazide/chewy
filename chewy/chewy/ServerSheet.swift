#if DEBUG
    import SwiftUI

    /// For the person who builds the app: which analysis answers the meals. Not a part of the game,
    /// and not in a Release build, which always asks the demo.
    struct ServerSheet: View {
        @Environment(CampSession.self) private var session
        @Environment(\.dismiss) private var dismiss
        @State private var line = ""
        @State private var check = Check.idle

        enum Check: Equatable {
            case idle, asking, refused, silent, unreadable, unsaved
            case answers(String)
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Analysis server").campHeading(22)
                    Spacer()
                    BackChip(label: "Close", close: true) { dismiss() }
                }
                HStack(alignment: .top, spacing: 10) {
                    CampIcon(mark).frame(width: 30, height: 30).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.subheadline.bold())
                        Text(detail).font(.footnote).foregroundStyle(Color.campInk.opacity(0.72))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                // The line holds the token, so the one in use is never shown again.
                TextField("Connection line", text: $line, prompt: Text(verbatim: "https://…/#token=…"), axis: .vertical)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    .font(.footnote.monospaced()).lineLimit(1...3)
                    .padding(10).background(Color.campCard, in: RoundedRectangle(cornerRadius: 12))
                    .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.campRim.opacity(0.4), lineWidth: 1.2) }
                    .accessibilityLabel("Connection line")
                HStack(spacing: 10) {
                    PasteButton(payloadType: String.self) { found in
                        line = found.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    }
                    Text("The computer prints this line: `python3.11 -m server.phone`.")
                        .font(.caption).foregroundStyle(Color.campInk.opacity(0.72))
                }
                Spacer(minLength: 0)
                if check == .silent, ServerLink(line: line) != nil {
                    CampButton(title: "Save without checking") { save(asking: false) }
                }
                CampButton(title: "Connect", primary: true) { save(asking: true) }
                    .disabled(line.isEmpty || check == .asking)
                if session.link != nil {
                    CampButton(title: "Go back to the demo") {
                        ServerLink.keep(nil)
                        session.connect(nil)
                        check = .idle
                    }
                }
            }
            .padding(18).foregroundStyle(Color.campInk).buttonStyle(.plain)
            .presentationDetents([.medium, .large]).presentationBackground(Color.campPaper)
            .task {
                // Opening the sheet asks the server in use, so its state is today's.
                guard let link = session.link, check == .idle else { return }
                check = .asking
                show(await session.greet(link))
            }
        }

        private var mark: String {
            switch check {
            case .asking: "lens"
            case .refused, .unreadable, .unsaved: "question"
            case .silent: "offline"
            case .answers: "check"
            case .idle: "antenna"
            }
        }
        private var title: LocalizedStringResource {
            switch check {
            case .asking: "Checking the connection"
            case .refused: "The server said no"
            case .silent: "The server doesn’t answer"
            case .unreadable: "This line doesn’t fit"
            case .unsaved: "Couldn’t save it"
            case .answers, .idle: session.link.map { "Connected: \($0.name)" } ?? "The demo answers"
            }
        }
        private var detail: LocalizedStringResource {
            switch check {
            case .asking: "Asking the server who answers."
            case .refused: "Check the token in the line, and the address."
            case .silent: "Check that the server is running and this device can reach it: at home or through Tailscale."
            case .unreadable: "It takes an https://… address with #token=… after it. Without TLS, only 127.0.0.1."
            case .unsaved: "The keychain didn’t take the line. The server stays connected until the app closes."
            case .answers(let provider): "Answers: \(provider). New meals go to the server."
            case .idle:
                session.link == nil
                    ? "The demo knows only the example dishes: your own photos will need details."
                    : "New meals go to the server."
            }
        }

        private func show(_ greeting: ServerAnalyzer.Greeting) {
            switch greeting {
            case .answers(let provider): check = .answers(provider)
            case .refused: check = .refused
            case .silent: check = .silent
            }
        }

        private func save(asking: Bool) {
            guard let link = ServerLink(line: line) else {
                check = .unreadable
                return
            }
            guard asking else {
                keep(link, as: .idle)
                return
            }
            check = .asking
            Task {
                let greeting = await session.greet(link)
                if case .answers(let provider) = greeting { keep(link, as: .answers(provider)) } else { show(greeting) }
            }
        }

        private func keep(_ link: ServerLink, as next: Check) {
            session.connect(link)
            line = ""
            check = ServerLink.keep(link) ? next : .unsaved
        }
    }
#endif

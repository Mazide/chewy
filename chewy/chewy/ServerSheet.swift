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
                    Text("Сервер разбора").campHeading(22)
                    Spacer()
                    BackChip(label: "Закрыть", close: true) { dismiss() }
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
                TextField("https://…/#token=…", text: $line, axis: .vertical)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    .font(.footnote.monospaced()).lineLimit(1...3)
                    .padding(10).background(Color.campCard, in: RoundedRectangle(cornerRadius: 12))
                    .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.campRim.opacity(0.4), lineWidth: 1.2) }
                    .accessibilityLabel("Строка подключения")
                HStack(spacing: 10) {
                    PasteButton(payloadType: String.self) { found in
                        line = found.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    }
                    Text("Строку печатает `python3.11 -m server.phone` на компьютере.")
                        .font(.caption).foregroundStyle(Color.campInk.opacity(0.72))
                }
                Spacer(minLength: 0)
                if check == .silent, ServerLink(line: line) != nil {
                    CampButton(title: "Сохранить без проверки") { save(asking: false) }
                }
                CampButton(title: "Подключить", primary: true) { save(asking: true) }
                    .disabled(line.isEmpty || check == .asking)
                if session.link != nil {
                    CampButton(title: "Вернуться к демо") {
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
            case .idle: session.link == nil ? "notes" : "check"
            }
        }
        private var title: String {
            switch check {
            case .asking: "Проверяем связь"
            case .refused: "Сервер не пустил"
            case .silent: "Сервер не отвечает"
            case .unreadable: "Строка не подходит"
            case .unsaved: "Не удалось сохранить"
            case .answers, .idle: session.link.map { "Подключён: " + $0.name } ?? "Отвечает демо"
            }
        }
        private var detail: String {
            switch check {
            case .asking: "Спрашиваем сервер, кто отвечает."
            case .refused: "Проверь токен в строке подключения и адрес."
            case .silent: "Проверь, что сервер запущен, а устройство видит его: дома или через Tailscale."
            case .unreadable: "Нужен адрес https://… и слово #token=… после него. Без TLS — только 127.0.0.1."
            case .unsaved: "Связка ключей не приняла строку. Сервер подключён до закрытия приложения."
            case .answers(let provider): "Разбирает: \(provider). Новые записи уходят на сервер."
            case .idle:
                session.link == nil
                    ? "Демо знает только примеры блюд: свои снимки получат «Нужны детали»."
                    : "Новые записи уходят на сервер."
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

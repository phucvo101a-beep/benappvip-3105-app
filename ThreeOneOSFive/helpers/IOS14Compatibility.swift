import SwiftUI
import UIKit

enum CompatSymbol {
    private static let fallbacks: [String: [String]] = [
        "apple.terminal": ["terminal.fill", "chevron.left.slash.chevron.right"],
        "iphone.gen2": ["iphone"],
        "iphone.gen3": ["iphone"],
        "checklist": ["list.bullet", "checkmark.circle"],
        "shield.lefthalf.filled": ["shield.lefthalf.fill", "checkmark.shield"],
        "sparkle": ["sparkles"],
        "globe.asia.australia.fill": ["globe"],
        "app.dashed": ["app", "square.dashed"],
        "photo.badge.plus": ["photo.on.rectangle.angled", "plus.circle"],
        "photo.stack": ["photo.on.rectangle.angled", "rectangle.stack"],
        "square.on.square.dashed": ["square.on.square", "doc.on.doc"],
        "doc.questionmark": ["doc.text", "doc.fill", "doc"],
        "folder.badge.questionmark": ["folder.fill.badge.questionmark", "folder.fill", "folder"],
        "clock.badge.checkmark.fill": ["clock.fill", "clock"],
        "app.badge.checkmark.fill": ["app.badge.fill", "checkmark.circle.fill"],
        "rectangle.portrait.and.arrow.right": ["arrow.right.square", "xmark.circle"],
        "power.circle.fill": ["power", "xmark.circle.fill"],
        "arrow.triangle.2.circlepath.circle.fill": ["arrow.triangle.2.circlepath", "arrow.clockwise"],
        "wifi.exclamationmark": ["wifi.slash", "wifi"],
        "theatermasks.fill": ["eyes", "sparkles"],
        "tshirt.fill": ["tag.fill", "square.grid.2x2.fill"],
        "shoeprints.fill": ["figure.walk", "bolt.fill"]
    ]

    static func resolve(_ preferred: String) -> String {
        if UIImage(systemName: preferred) != nil {
            return preferred
        }
        if let candidates = fallbacks[preferred] {
            for candidate in candidates where UIImage(systemName: candidate) != nil {
                return candidate
            }
            if let first = candidates.first {
                return first
            }
        }
        return preferred
    }
}

enum CompatMaterialKind {
    case ultraThin
    case thin
    case regular
    case thick
    case bar
}

private struct CompatBlurEffectView: UIViewRepresentable {
    let style: UIBlurEffect.Style

    func makeUIView(context: Context) -> UIVisualEffectView {
        UIVisualEffectView(effect: UIBlurEffect(style: style))
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: style)
    }
}

struct CompatMaterialView: View {
    let kind: CompatMaterialKind
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if #available(iOS 15.0, *) {
            switch kind {
            case .ultraThin:
                Rectangle().fill(.ultraThinMaterial)
            case .thin:
                Rectangle().fill(.thinMaterial)
            case .regular:
                Rectangle().fill(.regularMaterial)
            case .thick:
                Rectangle().fill(.thickMaterial)
            case .bar:
                Rectangle().fill(.bar)
            }
        } else {
            ZStack {
                CompatBlurEffectView(style: legacyBlurStyle)
                Color.black.opacity(legacyTintOpacity)
            }
        }
    }

    private var legacyBlurStyle: UIBlurEffect.Style {
        let isDark = colorScheme == .dark
        switch kind {
        case .ultraThin:
            return isDark ? .systemUltraThinMaterialDark : .systemUltraThinMaterialLight
        case .thin:
            return isDark ? .systemThinMaterialDark : .systemThinMaterialLight
        case .regular, .bar:
            return isDark ? .systemMaterialDark : .systemMaterialLight
        case .thick:
            return isDark ? .systemThickMaterialDark : .systemThickMaterialLight
        }
    }

    private var legacyTintOpacity: Double {
        switch kind {
        case .ultraThin: return 0.14
        case .thin: return 0.18
        case .regular: return 0.22
        case .thick: return 0.28
        case .bar: return 0.24
        }
    }
}

enum CompatControlSize {
    case mini
    case small
    case regular
    case large
}

enum CompatButtonStyleKind {
    case bordered
    case borderedProminent
    case borderless
}

enum CompatButtonRole {
    case cancel
    case destructive
}

enum CompatTextAutocapitalization {
    case never
    case words
    case sentences
    case characters

    var uiType: UITextAutocapitalizationType {
        switch self {
        case .never: return .none
        case .words: return .words
        case .sentences: return .sentences
        case .characters: return .allCharacters
        }
    }
}

enum CompatSubmitLabel {
    case done
    case go
    case join
    case next
    case `return`
    case route
    case search
    case send
    case `continue`
}

enum CompatScrollDismissesKeyboardMode {
    case automatic
    case immediately
    case interactively
    case never
}

enum CompatVisibility {
    case automatic
    case visible
    case hidden
}

enum CompatVerticalEdge {
    case top
    case bottom
}

struct CompatRoleButton<Label: View>: View {
    let role: CompatButtonRole?
    let action: () -> Void
    private let labelBuilder: () -> Label

    init(role: CompatButtonRole? = nil, action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
        self.role = role
        self.action = action
        self.labelBuilder = label
    }

    var body: some View {
        if #available(iOS 15.0, *) {
            Button(role: mappedRole, action: action, label: labelBuilder)
        } else {
            Button(action: action) {
                labelBuilder()
                    .foregroundColor(role == .destructive ? .red : nil)
            }
        }
    }

    @available(iOS 15.0, *)
    private var mappedRole: ButtonRole? {
        switch role {
        case .cancel: return .cancel
        case .destructive: return .destructive
        case .none: return nil
        }
    }
}

extension CompatRoleButton where Label == Text {
    init(_ title: String, role: CompatButtonRole? = nil, action: @escaping () -> Void) {
        self.role = role
        self.action = action
        self.labelBuilder = { Text(title) }
    }
}

private struct CompatBorderedButtonStyle: ButtonStyle {
    let prominent: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(prominent ? AppTheme.accent : Color.white.opacity(0.11))
            )
            .foregroundColor(prominent ? Color.black : Color.white)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(prominent ? 0.0 : 0.16), lineWidth: 1)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.78 : 1.0) : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
    }
}

struct CompatNavigationStack<Content: View>: View {
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            NavigationStack(content: content)
        } else {
            NavigationView(content: content)
                .navigationViewStyle(StackNavigationViewStyle())
        }
    }
}

struct CompatNavigationSplitView<Sidebar: View, Detail: View>: View {
    private let sidebar: () -> Sidebar
    private let detail: () -> Detail

    init(@ViewBuilder sidebar: @escaping () -> Sidebar, @ViewBuilder detail: @escaping () -> Detail) {
        self.sidebar = sidebar
        self.detail = detail
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            NavigationSplitView {
                sidebar()
                    .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 280)
            } detail: {
                detail()
            }
            .navigationSplitViewStyle(.balanced)
        } else {
            NavigationView {
                sidebar()
                detail()
            }
            .navigationViewStyle(DoubleColumnNavigationViewStyle())
        }
    }
}

struct CompatLabeledContent<Label: View, Content: View>: View {
    private let labelBuilder: () -> Label
    private let contentBuilder: () -> Content

    init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder label: @escaping () -> Label) {
        self.contentBuilder = content
        self.labelBuilder = label
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            LabeledContent(content: contentBuilder, label: labelBuilder)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                labelBuilder()
                Spacer(minLength: 12)
                contentBuilder()
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.trailing)
            }
        }
    }
}

extension CompatLabeledContent where Label == Text, Content == Text {
    init(_ title: String, value: String) {
        self.labelBuilder = { Text(title) }
        self.contentBuilder = { Text(value) }
    }
}

extension CompatLabeledContent where Label == Text {
    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.labelBuilder = { Text(title) }
        self.contentBuilder = content
    }
}

struct CompatViewThatFits<Horizontal: View, Vertical: View>: View {
    @Environment(\.sizeCategory) private var sizeCategory
    private let horizontal: () -> Horizontal
    private let vertical: () -> Vertical

    init(@ViewBuilder horizontal: @escaping () -> Horizontal, @ViewBuilder vertical: @escaping () -> Vertical) {
        self.horizontal = horizontal
        self.vertical = vertical
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                horizontal()
                vertical()
            }
        } else if sizeCategory.isAccessibilityCategory {
            vertical()
        } else {
            horizontal()
        }
    }
}

struct CompatActionItem: Identifiable {
    let id = UUID()
    let title: String
    let role: CompatButtonRole?
    let action: () -> Void

    init(_ title: String, role: CompatButtonRole? = nil, action: @escaping () -> Void = {}) {
        self.title = title
        self.role = role
        self.action = action
    }

    @available(iOS 15.0, *)
    var uiButtonRole: ButtonRole? {
        switch role {
        case .cancel: return .cancel
        case .destructive: return .destructive
        case .none: return nil
        }
    }
}

@MainActor
enum CompatModalPresenter {
    private static func topmostViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let activeScene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        let window = activeScene?.windows.first { $0.isKeyWindow } ?? activeScene?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }

    static func presentAlert(
        title: String,
        message: String? = nil,
        preferredStyle: UIAlertController.Style,
        actions: [CompatActionItem],
        onDismiss: @escaping () -> Void
    ) {
        guard let host = topmostViewController() else {
            onDismiss()
            return
        }
        let alert = UIAlertController(title: title, message: message, preferredStyle: preferredStyle)
        for item in actions {
            let uiStyle: UIAlertAction.Style
            switch item.role {
            case .cancel: uiStyle = .cancel
            case .destructive: uiStyle = .destructive
            case .none: uiStyle = .default
            }
            alert.addAction(UIAlertAction(title: item.title, style: uiStyle) { _ in
                onDismiss()
                item.action()
            })
        }
        if preferredStyle == .actionSheet, let popover = alert.popoverPresentationController {
            popover.sourceView = host.view
            popover.sourceRect = CGRect(
                x: host.view.bounds.midX,
                y: host.view.bounds.maxY - 24,
                width: 1,
                height: 1
            )
            popover.permittedArrowDirections = []
        }
        host.present(alert, animated: true)
    }

    static func presentTextPrompt(
        title: String,
        message: String? = nil,
        initialText: String,
        placeholder: String,
        confirmTitle: String,
        cancelTitle: String,
        onConfirm: @escaping (String) -> Void,
        onCancel: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        guard let host = topmostViewController() else {
            onDismiss()
            return
        }
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addTextField { textField in
            textField.text = initialText
            textField.placeholder = placeholder
            textField.autocorrectionType = .no
        }
        alert.addAction(UIAlertAction(title: cancelTitle, style: .cancel) { _ in
            onDismiss()
            onCancel()
        })
        alert.addAction(UIAlertAction(title: confirmTitle, style: .default) { _ in
            let updated = alert.textFields?.first?.text ?? initialText
            onDismiss()
            onConfirm(updated)
        })
        host.present(alert, animated: true)
    }
}

@MainActor
enum CompatSharePresenter {
    static func present(items: [Any]) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let activeScene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        let window = activeScene?.windows.first { $0.isKeyWindow } ?? activeScene?.windows.first
        var host = window?.rootViewController
        while let presented = host?.presentedViewController {
            host = presented
        }
        guard let presenter = host else { return }
        let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(
                x: presenter.view.bounds.midX,
                y: presenter.view.bounds.midY,
                width: 1,
                height: 1
            )
            popover.permittedArrowDirections = []
        }
        presenter.present(activityVC, animated: true)
    }
}

struct CompatShareURLButton<Label: View>: View {
    let url: URL
    private let labelBuilder: () -> Label

    init(url: URL, @ViewBuilder label: @escaping () -> Label) {
        self.url = url
        self.labelBuilder = label
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            ShareLink(item: url, label: labelBuilder)
        } else {
            Button(action: { CompatSharePresenter.present(items: [url]) }, label: labelBuilder)
        }
    }
}

struct CompatShareTextButton<Label: View>: View {
    let text: String
    private let labelBuilder: () -> Label

    init(text: String, @ViewBuilder label: @escaping () -> Label) {
        self.text = text
        self.labelBuilder = label
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            ShareLink(item: text, label: labelBuilder)
        } else {
            Button(action: { CompatSharePresenter.present(items: [text]) }, label: labelBuilder)
        }
    }
}

enum CompatURLSession {
    static func download(using session: URLSession, from url: URL) async throws -> (URL, URLResponse) {
        if #available(iOS 15.0, *) {
            return try await session.download(from: url)
        }
        return try await withCheckedThrowingContinuation { continuation in
            let task = session.downloadTask(with: url) { tempURL, response, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let tempURL, let response else {
                    continuation.resume(throwing: URLError(.badServerResponse))
                    return
                }
                let persistedURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("compat-dl-\(UUID().uuidString)")
                do {
                    if FileManager.default.fileExists(atPath: persistedURL.path) {
                        try FileManager.default.removeItem(at: persistedURL)
                    }
                    try FileManager.default.copyItem(at: tempURL, to: persistedURL)
                    continuation.resume(returning: (persistedURL, response))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
            task.resume()
        }
    }
}

private struct CompatAlertModifier: ViewModifier {
    let title: String
    @Binding var isPresented: Bool
    let message: String?
    let actions: [CompatActionItem]

    func body(content: Content) -> some View {
        if #available(iOS 15.0, *) {
            content.alert(title, isPresented: $isPresented) {
                ForEach(actions) { item in
                    Button(role: item.uiButtonRole, action: item.action) {
                        Text(item.title)
                    }
                }
            } message: {
                if let message {
                    Text(message)
                }
            }
        } else {
            content.onChange(of: isPresented) { presented in
                guard presented else { return }
                CompatModalPresenter.presentAlert(
                    title: title,
                    message: message,
                    preferredStyle: .alert,
                    actions: actions
                ) {
                    isPresented = false
                }
            }
        }
    }
}

private struct CompatConfirmationDialogModifier: ViewModifier {
    let title: String
    @Binding var isPresented: Bool
    let titleVisibility: CompatVisibility
    let message: String?
    let actions: [CompatActionItem]

    func body(content: Content) -> some View {
        if #available(iOS 15.0, *) {
            content.confirmationDialog(
                title,
                isPresented: $isPresented,
                titleVisibility: mappedVisibility
            ) {
                ForEach(actions) { item in
                    Button(role: item.uiButtonRole, action: item.action) {
                        Text(item.title)
                    }
                }
            } message: {
                if let message {
                    Text(message)
                }
            }
        } else {
            content.onChange(of: isPresented) { presented in
                guard presented else { return }
                CompatModalPresenter.presentAlert(
                    title: titleVisibility == .hidden && title.isEmpty ? "" : title,
                    message: message,
                    preferredStyle: .actionSheet,
                    actions: actions
                ) {
                    isPresented = false
                }
            }
        }
    }

    @available(iOS 15.0, *)
    private var mappedVisibility: Visibility {
        switch titleVisibility {
        case .automatic: return .automatic
        case .visible: return .visible
        case .hidden: return .hidden
        }
    }
}

private struct CompatTextPromptAlertModifier: ViewModifier {
    let title: String
    @Binding var isPresented: Bool
    let message: String?
    @Binding var text: String
    let placeholder: String
    let confirmTitle: String
    let cancelTitle: String
    let onConfirm: () -> Void
    let onCancel: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.alert(title, isPresented: $isPresented) {
                TextField(placeholder, text: $text)
                CompatRoleButton(cancelTitle, role: .cancel, action: onCancel)
                Button(confirmTitle, action: onConfirm)
            } message: {
                if let message {
                    Text(message)
                }
            }
        } else {
            content.onChange(of: isPresented) { presented in
                guard presented else { return }
                CompatModalPresenter.presentTextPrompt(
                    title: title,
                    message: message,
                    initialText: text,
                    placeholder: placeholder,
                    confirmTitle: confirmTitle,
                    cancelTitle: cancelTitle,
                    onConfirm: { newValue in
                        text = newValue
                        onConfirm()
                    },
                    onCancel: onCancel
                ) {
                    isPresented = false
                }
            }
        }
    }
}

extension View {
    func compatForegroundStyle(_ color: Color) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                foregroundStyle(color)
            } else {
                foregroundColor(color)
            }
        }
    }

    func compatForegroundStyle(_ gradient: LinearGradient) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                foregroundStyle(gradient)
            } else {
                overlay(gradient).mask(self)
            }
        }
    }

    func compatTertiaryForegroundStyle() -> some View {
        Group {
            if #available(iOS 15.0, *) {
                foregroundStyle(.tertiary)
            } else {
                foregroundColor(Color.secondary.opacity(0.62))
            }
        }
    }

    func compatTint(_ color: Color) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                tint(color)
            } else {
                accentColor(color)
            }
        }
    }

    func compatProgressTint(_ color: Color) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                tint(color)
            } else {
                progressViewStyle(CircularProgressViewStyle(tint: color))
            }
        }
    }

    func compatBackground<S: Shape>(_ color: Color, in shape: S) -> some View {
        background(shape.fill(color))
    }

    func compatBackground<S: Shape>(_ gradient: LinearGradient, in shape: S) -> some View {
        background(shape.fill(gradient))
    }

    func compatMaterialBackground<S: Shape>(_ kind: CompatMaterialKind, in shape: S) -> some View {
        background(CompatMaterialView(kind: kind).clipShape(shape))
    }

    func compatBackground<V: View>(alignment: Alignment = .center, @ViewBuilder _ content: () -> V) -> some View {
        background(content(), alignment: alignment)
    }

    func compatOverlay<V: View>(alignment: Alignment = .center, @ViewBuilder _ content: () -> V) -> some View {
        overlay(content(), alignment: alignment)
    }

    func compatMask<V: View>(alignment: Alignment = .center, @ViewBuilder _ maskContent: () -> V) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                mask(alignment: alignment, maskContent)
            } else {
                mask(ZStack(alignment: alignment) { maskContent() })
            }
        }
    }

    func compatFontWeight(_ weight: Font.Weight) -> some View {
        Group {
            if #available(iOS 16.0, *) {
                fontWeight(weight)
            } else {
                self
            }
        }
    }

    func compatTextSelectionEnabled() -> some View {
        Group {
            if #available(iOS 15.0, *) {
                textSelection(.enabled)
            } else {
                self
            }
        }
    }

    func compatMonospacedDigit() -> some View {
        Group {
            if #available(iOS 15.0, *) {
                monospacedDigit()
            } else {
                self
            }
        }
    }

    func compatControlSize(_ size: CompatControlSize) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                switch size {
                case .mini: controlSize(.mini)
                case .small: controlSize(.small)
                case .regular: controlSize(.regular)
                case .large: controlSize(.large)
                }
            } else {
                self
            }
        }
    }

    func compatButtonStyle(_ kind: CompatButtonStyleKind) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                switch kind {
                case .bordered: buttonStyle(.bordered)
                case .borderedProminent: buttonStyle(.borderedProminent)
                case .borderless: buttonStyle(.borderless)
                }
            } else {
                switch kind {
                case .bordered: buttonStyle(CompatBorderedButtonStyle(prominent: false))
                case .borderedProminent: buttonStyle(CompatBorderedButtonStyle(prominent: true))
                case .borderless: buttonStyle(PlainButtonStyle())
                }
            }
        }
    }

    func compatTextInputAutocapitalization(_ cap: CompatTextAutocapitalization) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                switch cap {
                case .never: textInputAutocapitalization(.never)
                case .words: textInputAutocapitalization(.words)
                case .sentences: textInputAutocapitalization(.sentences)
                case .characters: textInputAutocapitalization(.characters)
                }
            } else {
                autocapitalization(cap.uiType)
            }
        }
    }

    func compatAutocorrectionDisabled(_ disable: Bool = true) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                autocorrectionDisabled(disable)
            } else {
                disableAutocorrection(disable)
            }
        }
    }

    func compatSubmitLabel(_ label: CompatSubmitLabel) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                switch label {
                case .done: submitLabel(.done)
                case .go: submitLabel(.go)
                case .join: submitLabel(.join)
                case .next: submitLabel(.next)
                case .return: submitLabel(.return)
                case .route: submitLabel(.route)
                case .search: submitLabel(.search)
                case .send: submitLabel(.send)
                case .continue: submitLabel(.continue)
                }
            } else {
                self
            }
        }
    }

    func compatOnSubmit(_ action: @escaping () -> Void) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                onSubmit(action)
            } else {
                self
            }
        }
    }

    func compatListRowSeparatorHidden() -> some View {
        Group {
            if #available(iOS 15.0, *) {
                listRowSeparator(.hidden)
            } else {
                self
            }
        }
    }

    func compatScrollContentBackgroundHidden() -> some View {
        Group {
            if #available(iOS 16.0, *) {
                scrollContentBackground(.hidden)
            } else {
                self
            }
        }
    }

    func compatScrollIndicatorsHidden() -> some View {
        Group {
            if #available(iOS 16.0, *) {
                scrollIndicators(.hidden)
            } else {
                self
            }
        }
    }

    func compatScrollDismissesKeyboard(_ mode: CompatScrollDismissesKeyboardMode) -> some View {
        Group {
            if #available(iOS 16.0, *) {
                switch mode {
                case .automatic: scrollDismissesKeyboard(.automatic)
                case .immediately: scrollDismissesKeyboard(.immediately)
                case .interactively: scrollDismissesKeyboard(.interactively)
                case .never: scrollDismissesKeyboard(.never)
                }
            } else {
                self
            }
        }
    }

    func compatHideNavigationBarToolbar() -> some View {
        Group {
            if #available(iOS 16.0, *) {
                toolbar(.hidden, for: .navigationBar)
            } else {
                navigationBarHidden(true)
            }
        }
    }

    @ViewBuilder
    func compatNavigationBarBackground(_ color: Color, visibility: CompatVisibility = .visible) -> some View {
        if #available(iOS 16.0, *) {
            switch visibility {
            case .hidden:
                toolbarBackground(color, for: .navigationBar)
                    .toolbarBackground(.hidden, for: .navigationBar)
            case .visible:
                toolbarBackground(color, for: .navigationBar)
                    .toolbarBackground(.visible, for: .navigationBar)
            case .automatic:
                toolbarBackground(color, for: .navigationBar)
                    .toolbarBackground(.automatic, for: .navigationBar)
            }
        } else {
            self
        }
    }

    @ViewBuilder
    func compatNavigationBarBackgroundVisibility(_ visibility: CompatVisibility) -> some View {
        if #available(iOS 16.0, *) {
            switch visibility {
            case .hidden:
                toolbarBackground(.hidden, for: .navigationBar)
            case .visible:
                toolbarBackground(.visible, for: .navigationBar)
            case .automatic:
                toolbarBackground(.automatic, for: .navigationBar)
            }
        } else {
            self
        }
    }

    @ViewBuilder
    func compatSafeAreaInset<InsetContent: View>(
        edge: CompatVerticalEdge,
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> InsetContent
    ) -> some View {
        if #available(iOS 15.0, *) {
            safeAreaInset(edge: edge == .top ? .top : .bottom, alignment: alignment, spacing: spacing, content: content)
        } else {
            VStack(alignment: alignment, spacing: spacing ?? 0) {
                if edge == .top {
                    content()
                    self
                } else {
                    self
                    content()
                }
            }
        }
    }

    func compatTask(
        priority: TaskPriority = .userInitiated,
        _ action: @escaping @MainActor @Sendable () async -> Void
    ) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                task(priority: priority) { @MainActor in
                    await action()
                }
            } else {
                onAppear {
                    Task(priority: priority) { @MainActor in
                        await action()
                    }
                }
            }
        }
    }

    func compatTask<ID: Equatable>(
        id: ID,
        priority: TaskPriority = .userInitiated,
        _ action: @escaping @MainActor @Sendable () async -> Void
    ) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                task(id: id, priority: priority) { @MainActor in
                    await action()
                }
            } else {
                onAppear {
                    Task(priority: priority) { @MainActor in
                        await action()
                    }
                }
                .onChange(of: id) { _ in
                    Task(priority: priority) { @MainActor in
                        await action()
                    }
                }
            }
        }
    }

    func compatSwipeActionsTrailing<Actions: View>(
        allowsFullSwipe: Bool = true,
        @ViewBuilder _ actions: @escaping () -> Actions
    ) -> some View {
        Group {
            if #available(iOS 15.0, *) {
                swipeActions(edge: .trailing, allowsFullSwipe: allowsFullSwipe, content: actions)
            } else {
                self
            }
        }
    }

    func compatClampDynamicTypeSizeToXXXLarge() -> some View {
        Group {
            if #available(iOS 15.0, *) {
                dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            } else {
                self
            }
        }
    }

    func compatNavigationDestination<Destination: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        Group {
            if #available(iOS 16.0, *) {
                navigationDestination(isPresented: isPresented, destination: destination)
            } else {
                background(
                    NavigationLink(destination: destination(), isActive: isPresented) {
                        EmptyView()
                    }
                    .hidden()
                )
            }
        }
    }

    func compatAlert(
        _ title: String,
        isPresented: Binding<Bool>,
        message: String? = nil,
        actions: [CompatActionItem]
    ) -> some View {
        modifier(CompatAlertModifier(title: title, isPresented: isPresented, message: message, actions: actions))
    }

    func compatConfirmationDialog(
        _ title: String,
        isPresented: Binding<Bool>,
        titleVisibility: CompatVisibility = .automatic,
        message: String? = nil,
        actions: [CompatActionItem]
    ) -> some View {
        modifier(
            CompatConfirmationDialogModifier(
                title: title,
                isPresented: isPresented,
                titleVisibility: titleVisibility,
                message: message,
                actions: actions
            )
        )
    }

    func compatTextPromptAlert(
        _ title: String,
        isPresented: Binding<Bool>,
        message: String? = nil,
        text: Binding<String>,
        placeholder: String = "",
        confirmTitle: String,
        cancelTitle: String,
        onConfirm: @escaping () -> Void,
        onCancel: @escaping () -> Void = {}
    ) -> some View {
        modifier(
            CompatTextPromptAlertModifier(
                title: title,
                isPresented: isPresented,
                message: message,
                text: text,
                placeholder: placeholder,
                confirmTitle: confirmTitle,
                cancelTitle: cancelTitle,
                onConfirm: onConfirm,
                onCancel: onCancel
            )
        )
    }
}

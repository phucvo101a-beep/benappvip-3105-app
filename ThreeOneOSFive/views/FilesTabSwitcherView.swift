import SwiftUI

struct FilesTabSwitcherView: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.presentationMode) private var presentationMode
    @Binding var session: FilesTabSession
    @State private var renameTargetID: UUID?
    @State private var renameText = ""

    var body: some View {
        CompatNavigationStack {
            List {
                ForEach(session.tabs) { tab in
                    Button {
                        session.selectTab(tab.id)
                        presentationMode.wrappedValue.dismiss()
                    } label: {
                        tabRow(tab)
                    }
                    .buttonStyle(.plain)
                    .contextMenu { tabActions(tab) }
                    .compatSwipeActionsTrailing(allowsFullSwipe: false) {
                        CompatRoleButton(role: .destructive) {
                            session.closeTab(tab.id)
                        } label: {
                            Label(language.text("browser.close_tab"), systemImage: "xmark")
                        }
                        Button {
                            beginRename(tab)
                        } label: {
                            Label(language.text("browser.rename_tab"), systemImage: "pencil")
                        }
                        .compatTint(AppTheme.accent)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .compatScrollContentBackgroundHidden()
            .compatBackground { AppPageBackground() }
            .navigationTitle(language.text("browser.tabs"))
            .navigationBarTitleDisplayMode(.inline)
            .compatNavigationBarBackground(AppTheme.pageBackground.opacity(0.94))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text("common.done")) { presentationMode.wrappedValue.dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        session.openTab()
                        presentationMode.wrappedValue.dismiss()
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(language.text("browser.new_tab"))
                }
            }
            .compatTextPromptAlert(
                language.text("browser.rename_tab"),
                isPresented: renamePresentation,
                message: language.text("browser.tab_name_message"),
                text: $renameText,
                placeholder: language.text("browser.tab_name"),
                confirmTitle: language.text("common.done"),
                cancelTitle: language.text("common.cancel"),
                onConfirm: {
                    if let renameTargetID {
                        session.renameTab(renameTargetID, to: renameText)
                    }
                    renameTargetID = nil
                },
                onCancel: {
                    renameTargetID = nil
                }
            )
        }
    }

    private func tabRow(_ tab: FilesTabState) -> some View {
        HStack(spacing: 12) {
            Image(systemName: tab.id == session.selectedTabID ? "folder.fill" : "folder")
                .compatForegroundStyle(tab.id == session.selectedTabID ? AppTheme.accent : Color.secondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                Text(tab.displayTitle(defaultTitle: language.text("browser.tabs_root")))
                    .font(.body.weight(tab.id == session.selectedTabID ? .semibold : .regular))
                    .compatForegroundStyle(Color.primary)
                    .lineLimit(1)
                Text(tab.currentPath ?? language.text("browser.tabs_root_detail"))
                    .font(.system(.caption, design: .monospaced))
                    .compatForegroundStyle(Color.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()
            if tab.id == session.selectedTabID {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.semibold))
                    .compatForegroundStyle(AppTheme.accent)
            }
        }
        .contentShape(Rectangle())
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private func tabActions(_ tab: FilesTabState) -> some View {
        Button {
            beginRename(tab)
        } label: {
            Label(language.text("browser.rename_tab"), systemImage: "pencil")
        }
        Button {
            session.closeOtherTabs(keeping: tab.id)
        } label: {
            Label(language.text("browser.close_other_tabs"), systemImage: CompatSymbol.resolve("square.on.square.dashed"))
        }
        CompatRoleButton(role: .destructive) {
            session.closeTab(tab.id)
        } label: {
            Label(language.text("browser.close_tab"), systemImage: "xmark")
        }
    }

    private var renamePresentation: Binding<Bool> {
        Binding(
            get: { renameTargetID != nil },
            set: { if !$0 { renameTargetID = nil } }
        )
    }

    private func beginRename(_ tab: FilesTabState) {
        renameText = tab.displayTitle(defaultTitle: language.text("browser.tabs_root"))
        renameTargetID = tab.id
    }
}

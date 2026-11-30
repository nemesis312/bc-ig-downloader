import AppKit
import SwiftUI

@main
struct InstagramReferencesApp: App {
    var body: some Scene {
        Window("Instagram References", id: "references") {
            ReferencesView()
        }
        .defaultSize(width: 540, height: 460)
        .windowResizability(.contentSize)
    }
}

@MainActor
private final class ReferencesModel: ObservableObject {
    @Published var link = ""
    @Published var cookies: URL?
    @Published var browser: SessionBrowser?
    @Published var optionsExpanded = false
    @Published var saving = false
    @Published var error: String?
    @Published var linkError: String?
    @Published var saved: SavedReference?
}

private struct ReferencesView: View {
    @AppStorage("destinationPath") private var destinationPath = ""
    @FocusState private var linkFocused: Bool
    @StateObject private var model = ReferencesModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 7) {
                Text("Instagram References")
                    .font(.largeTitle.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("Save a post’s photos and videos to a folder you choose.")
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Instagram link").font(.headline)
                    TextField("https://www.instagram.com/p/…", text: $model.link)
                        .accessibilityLabel("Instagram link")
                        .textFieldStyle(.roundedBorder)
                        .focused($linkFocused)
                        .onChange(of: model.link) { _, _ in model.linkError = nil }
                    if let linkError = model.linkError {
                        Text(linkError).foregroundStyle(.red)
                    }
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text("Save to").font(.headline)
                    HStack(spacing: 12) {
                        Image(systemName: "folder").accessibilityHidden(true)
                        Text(destinationPath.isEmpty ? "Choose a destination folder" : destinationPath)
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .help(destinationPath)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button("Choose Folder…", action: chooseDestination)
                    }
                }

                DisclosureGroup("Instagram sign-in", isExpanded: $model.optionsExpanded) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Choose the browser where you’re signed in to Instagram. The app uses that browser’s Instagram session when you click Save Post.")
                            .foregroundStyle(.secondary)
                        HStack {
                            Picker("Browser", selection: $model.browser) {
                                Text("None").tag(nil as SessionBrowser?)
                                ForEach(SessionBrowser.allCases, id: \.self) { browser in
                                    Text(browser.name).tag(Optional(browser))
                                }
                            }
                            .fixedSize()
                            .onChange(of: model.browser) { _, browser in
                                if browser != nil { model.cookies = nil }
                            }
                            if let browser = model.browser, let post = try? InstagramPost(model.link) {
                                Button("Open Post in \(browser.name)") {
                                    openPost(post, in: browser)
                                }
                            }
                        }
                        if model.browser == nil {
                            HStack {
                                Button("Choose Cookies File…", action: chooseCookies)
                                if let cookies = model.cookies {
                                    Text(cookies.lastPathComponent).lineLimit(1)
                                    Button("Remove") { model.cookies = nil }
                                }
                            }
                        }
                    }
                    .padding(.top, 8)
                }
            }
            .disabled(model.saving)

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                if let error = model.error {
                    Label(error, systemImage: "exclamationmark.circle")
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }
                if let saved = model.saved {
                    let itemLabel = saved.count == 1 ? "file" : "files"
                    let status = saved.alreadySaved ? "Already saved" : "Saved"
                    Label("\(status) · \(saved.count) \(itemLabel)", systemImage: "checkmark.circle")
                }
                HStack {
                    if model.saving {
                        ProgressView().controlSize(.small)
                        Text("Saving post…").foregroundStyle(.secondary)
                    } else if let saved = model.saved {
                        Button("Open Saved Folder") { NSWorkspace.shared.open(saved.folder) }
                    }
                    Spacer()
                    Button("Save Post", action: save)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .disabled(model.saving || model.link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .controlSize(.large)
        .padding(28)
        .frame(width: 540)
        .onAppear { linkFocused = true }
    }

    private func chooseDestination() {
        let panel = NSOpenPanel()
        panel.title = "Choose a destination folder"
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        if !destinationPath.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: destinationPath)
        }
        if panel.runModal() == .OK, let folder = panel.url {
            destinationPath = folder.path
        }
    }

    private func chooseCookies() {
        let panel = NSOpenPanel()
        panel.title = "Choose an Instagram cookies file"
        panel.prompt = "Choose"
        if panel.runModal() == .OK {
            model.cookies = panel.url
        }
    }

    private func openPost(_ post: InstagramPost, in browser: SessionBrowser) {
        guard let application = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: browser.bundleIdentifier
        ) else {
            model.error = "\(browser.name) isn’t installed. Choose a browser you have installed."
            return
        }
        Task {
            do {
                _ = try await NSWorkspace.shared.open(
                    [post.url], withApplicationAt: application, configuration: .init()
                )
            } catch {
                model.error = "Couldn’t open \(browser.name). Open the post in your browser and try again."
            }
        }
    }

    private func save() {
        model.saved = nil
        model.error = nil
        model.linkError = nil
        let post: InstagramPost
        do {
            post = try InstagramPost(model.link)
        } catch {
            model.linkError = error.localizedDescription
            linkFocused = true
            return
        }
        if destinationPath.isEmpty { chooseDestination() }
        guard !destinationPath.isEmpty else { return }

        let destination = URL(fileURLWithPath: destinationPath, isDirectory: true)
        let sessionFile = model.cookies
        let browser = model.browser
        model.saving = true
        Task {
            do {
                model.saved = try await Task.detached(priority: .userInitiated) {
                    try ReferenceDownload.save(post, in: destination, cookies: sessionFile, browser: browser)
                }.value
            } catch DownloadError.signIn(let message) {
                model.optionsExpanded = true
                model.error = message
            } catch {
                model.error = error.localizedDescription
            }
            model.saving = false
        }
    }
}

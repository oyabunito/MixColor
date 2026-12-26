import AppKit
import AVFoundation
import MurmureCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private enum ModelState { case downloading(Int), loading, ready, failed(String) }

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let recorder = Recorder()
    private let transcriber = Transcriber()
    private let hotkeys = HotkeyMonitor()
    private let overlay = Overlay()

    private var modelState: ModelState = .loading { didSet { refreshIcon() } }
    private var download: ModelDownload?
    private var modelGeneration = 0
    private var isRecording = false { didSet { refreshIcon() } }
    private var pendingTranscriptions = 0
    private var recordingLimit: DispatchWorkItem?
    private var hasAccessibility = false
    /// Gardé en mémoire seulement, effacé à la fermeture.
    private var history: [String] = []

    // MARK: Cycle de vie

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        refreshIcon()

        let overlayModel = overlay.model
        recorder.onLevel = { level in DispatchQueue.main.async { overlayModel.push(level) } }
        hotkeys.onAction = { [weak self] action in
            MainActor.assumeIsolated { self?.perform(action) }
        }

        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        watchAccessibility()
        prepareModel()
    }

    func applicationWillTerminate(_ notification: Notification) {
        _ = recorder.stop()
        transcriber.unload()
    }

    /// macOS ne prévient pas quand l'autorisation change : on vérifie régulièrement.
    private func watchAccessibility() {
        let trusted = AXIsProcessTrusted()
        if trusted != hasAccessibility {
            hasAccessibility = trusted
            if trusted {
                hotkeys.start()
                overlay.show(.message("Murmure est prêt : maintiens \(Settings.hotkey.title) et parle"))
            } else {
                hotkeys.stop()
                cancelRecording()
            }
            refreshIcon()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.watchAccessibility() }
    }

    // MARK: Modèle

    private func prepareModel() {
        let model = Settings.model
        modelGeneration += 1
        let generation = modelGeneration
        download?.cancel()
        download = nil

        guard !model.isDownloaded else { return load(model, generation) }

        modelState = .downloading(0)
        let download = ModelDownload()
        self.download = download
        download.start(model, progress: { [weak self] fraction in
            DispatchQueue.main.async {
                guard let self, self.modelGeneration == generation, case .downloading(let old) = self.modelState else { return }
                let percent = Int(fraction * 100)
                if percent != old { self.modelState = .downloading(percent) }
            }
        }, completion: { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.modelGeneration == generation else { return }
                switch result {
                case .success: self.load(model, generation)
                case .failure(let error): self.modelState = .failed(error.localizedDescription)
                }
            }
        })
    }

    private func load(_ model: WhisperModel, _ generation: Int) {
        modelState = .loading
        transcriber.load(model) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.modelGeneration == generation else { return }
                switch result {
                case .success: self.modelState = .ready
                case .failure(let error): self.modelState = .failed(error.localizedDescription)
                }
            }
        }
    }

    // MARK: Dictée

    private func perform(_ action: HotkeyMachine.Action) {
        switch action {
        case .start: startRecording()
        case .lock: if isRecording { overlay.show(.recording(locked: true)) }
        case .finish: finishRecording()
        case .cancel: cancelRecording()
        case .none, .waitForSecondTap: break
        }
    }

    private func startRecording() {
        guard case .ready = modelState else {
            overlay.show(.message(modelStatus ?? "Modèle en préparation…"))
            return
        }
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            overlay.show(.message("Autorise le micro dans Réglages Système"))
            return
        }
        do {
            try recorder.start()
            isRecording = true
            overlay.show(.recording(locked: false))
            // Garde-fou si une dictée mains libres est oubliée.
            let limit = DispatchWorkItem { [weak self] in
                self?.hotkeys.reset()
                self?.finishRecording()
            }
            recordingLimit = limit
            DispatchQueue.main.asyncAfter(deadline: .now() + 600, execute: limit)
        } catch {
            overlay.show(.message(error.localizedDescription))
        }
    }

    private func cancelRecording() {
        guard isRecording else { return }
        recordingLimit?.cancel()
        _ = recorder.stop()
        isRecording = false
        pendingTranscriptions > 0 ? overlay.show(.transcribing) : overlay.hide()
    }

    private func finishRecording() {
        guard isRecording else { return }
        recordingLimit?.cancel()
        let samples = recorder.stop()
        isRecording = false
        pendingTranscriptions += 1
        overlay.show(.transcribing)

        let options = Transcriber.Options(language: Settings.language, vocabulary: Settings.vocabulary,
                                          removeFillers: Settings.removeFillers)
        transcriber.transcribe(samples, options: options) { [weak self] result in
            DispatchQueue.main.async { self?.deliver(result) }
        }
    }

    private func deliver(_ result: Result<String, Error>) {
        pendingTranscriptions -= 1
        // Une nouvelle dictée a pu commencer : on laisse alors sa pastille affichée.
        let showsOverlay = !isRecording && pendingTranscriptions == 0
        switch result {
        case .success(""):
            if showsOverlay { overlay.show(.message("Rien entendu")) }
        case .success(let text):
            history.insert(text, at: 0)
            history = Array(history.prefix(10))
            // L'espace final permet d'enchaîner les dictées.
            Paster.paste(text + " ")
            if showsOverlay { overlay.hide() }
        case .failure(let error):
            if showsOverlay { overlay.show(.message(error.localizedDescription)) }
        }
    }

    // MARK: Menu

    private var modelStatus: String? {
        switch modelState {
        case .downloading(let percent): return "Téléchargement du modèle : \(percent) %"
        case .loading: return "Chargement du modèle…"
        case .failed(let message): return message
        case .ready: return nil
        }
    }

    private func refreshIcon() {
        var symbol = "waveform"
        var title = ""
        if isRecording { symbol = "mic.fill" }
        else if !hasAccessibility { symbol = "exclamationmark.triangle" }
        else if case .failed = modelState { symbol = "exclamationmark.triangle" }
        if case .downloading(let percent) = modelState { title = " \(percent) %" }
        statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Murmure")
        statusItem.button?.imagePosition = .imageLeading
        statusItem.button?.title = title
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let ready = "Maintiens \(Settings.hotkey.title) pour dicter (double appui : mains libres)"
        menu.addItem(withTitle: modelStatus ?? ready, action: nil, keyEquivalent: "")
        if case .failed = modelState { add("Réessayer", #selector(retryModel), to: menu) }
        if !hasAccessibility {
            add("⚠️ Autoriser l'accessibilité…", #selector(openAccessibility), to: menu)
        }
        if AVCaptureDevice.authorizationStatus(for: .audio) != .authorized {
            add("⚠️ Autoriser le micro…", #selector(openMicrophone), to: menu)
        }
        menu.addItem(.separator())

        let recent = submenu("Dernières dictées (clic pour copier)", in: menu)
        if history.isEmpty { recent.addItem(withTitle: "Aucune", action: nil, keyEquivalent: "") }
        for text in history {
            add(text.count > 60 ? text.prefix(60) + "…" : text, #selector(copyHistory), to: recent, value: text)
        }
        menu.addItem(.separator())

        let keys = submenu("Touche de dictée", in: menu)
        for key in HotkeyChoice.allCases {
            add(key.title, #selector(pickHotkey), to: keys, value: key.rawValue, checked: key == Settings.hotkey)
        }
        let languages = submenu("Langue", in: menu)
        for (code, name) in [("fr", "Français"), ("en", "Anglais"), ("es", "Espagnol"), ("de", "Allemand"),
                             ("it", "Italien"), ("pt", "Portugais"), ("auto", "Détection automatique")] {
            add(name, #selector(pickLanguage), to: languages, value: code, checked: code == Settings.language)
        }
        let models = submenu("Modèle", in: menu)
        for model in WhisperModel.all {
            add(model.title, #selector(pickModel), to: models, value: model.id, checked: model == Settings.model)
        }
        add("Vocabulaire personnel…", #selector(editVocabulary), to: menu)
        add("Supprimer les « euh »", #selector(toggleFillers), to: menu, checked: Settings.removeFillers)
        add("Lancer à l'ouverture du Mac", #selector(toggleLogin), to: menu,
            checked: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quitter Murmure", action: #selector(NSApplication.terminate), keyEquivalent: "q")
    }

    private func add(_ title: String, _ action: Selector, to menu: NSMenu, value: String? = nil, checked: Bool = false) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = value
        item.state = checked ? .on : .off
        menu.addItem(item)
    }

    private func submenu(_ title: String, in menu: NSMenu) -> NSMenu {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let child = NSMenu()
        item.submenu = child
        menu.addItem(item)
        return child
    }

    @objc private func retryModel() { prepareModel() }
    @objc private func openAccessibility() { openPrivacy("Privacy_Accessibility") }
    @objc private func openMicrophone() { openPrivacy("Privacy_Microphone") }

    private func openPrivacy(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }

    @objc private func copyHistory(_ item: NSMenuItem) {
        if let text = item.representedObject as? String { Paster.copy(text) }
    }

    @objc private func pickHotkey(_ item: NSMenuItem) {
        guard let key = (item.representedObject as? String).flatMap(HotkeyChoice.init) else { return }
        cancelRecording()
        hotkeys.reset()
        Settings.hotkey = key
    }

    @objc private func pickLanguage(_ item: NSMenuItem) {
        if let code = item.representedObject as? String { Settings.language = code }
    }

    @objc private func pickModel(_ item: NSMenuItem) {
        guard let model = WhisperModel.find(item.representedObject as? String), model != Settings.model else { return }
        Settings.model = model
        prepareModel()
    }

    @objc private func toggleFillers() { Settings.removeFillers.toggle() }

    @objc private func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            try service.status == .enabled ? service.unregister() : service.register()
        } catch {
            overlay.show(.message(error.localizedDescription))
        }
    }

    @objc private func editVocabulary() {
        let alert = NSAlert()
        alert.messageText = "Vocabulaire personnel"
        alert.informativeText = "Noms propres et mots techniques que Murmure doit bien écrire, séparés par des virgules."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 80))
        field.stringValue = Settings.vocabulary
        field.placeholderString = "Prénoms, marques, jargon"
        alert.accessoryView = field
        alert.addButton(withTitle: "Enregistrer")
        alert.addButton(withTitle: "Annuler")
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { Settings.vocabulary = field.stringValue }
    }
}

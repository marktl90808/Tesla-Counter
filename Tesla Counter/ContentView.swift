//
//  ContentView.swift
//  Tesla Counter
//
//  FINAL VERSION — SAFE RECORDING + SOUNDENGINE + CLEAN UI
//

import SwiftUI
import AVFoundation
import CoreHaptics

struct ContentView: View {

    // MARK: - ViewModel
    @ObservedObject var viewModel = TapCountViewModel()

    // MARK: - UI State
    @State private var showAlert = false
    @State private var showPreferences = false
    @State private var showSplash = true
    @State private var currentImageIndex = 0

    // MARK: - Toggles
    @State private var iSoundOn = true
    @State private var hapticsOn = true

    // MARK: - Celebration Multiple
    @State private var celebrationMultiple: Int =
        UserDefaults.standard.integer(forKey: "CelebrationMultiple") == 0
        ? 25
        : UserDefaults.standard.integer(forKey: "CelebrationMultiple")

    // MARK: - Custom Sounds
    @State private var customSoundURL: URL?
    @State private var customSoundName: String = ""
    @State private var customCTSoundURL: URL?
    @State private var customCTSoundName: String = ""

    @State private var audioRecorder: AVAudioRecorder?
    @State private var ctAudioRecorder: AVAudioRecorder?
    @State private var isRecording = false
    @State private var isCTRecording = false

    @State private var speechSynthesizer = AVSpeechSynthesizer()

    // MARK: - Haptics
    private let lightHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let heavyHaptic = UIImpactFeedbackGenerator(style: .heavy)
    private let notifyHaptic = UINotificationFeedbackGenerator()

    // MARK: - Helpers
    private func documentsDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    // MARK: - Bookmark Save/Load
    private func saveBookmark(for url: URL?, key: String) {
        if let url = url, let bookmark = try? url.bookmarkData() {
            UserDefaults.standard.set(bookmark, forKey: key)
        }
    }

    private func loadBookmark(key: String) -> URL? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        var stale = false
        return try? URL(resolvingBookmarkData: data, bookmarkDataIsStale: &stale)
    }

    // MARK: - SAFE RECORDING LOGIC
    private func beginRecording(isCT: Bool = false) {

        let permissionHandler: (Bool) -> Void = { granted in
            DispatchQueue.main.async {
                guard granted else { return }

                do {
                    let session = AVAudioSession.sharedInstance()
                    try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
                    try session.setActive(true)

                    let filename = isCT ? "cybertruckCustom.m4a" : "teslaCustom.m4a"
                    let url = documentsDirectory().appendingPathComponent(filename)

                    // SAFETY: Delete old file first
                    if FileManager.default.fileExists(atPath: url.path) {
                        try? FileManager.default.removeItem(at: url)
                    }

                    let settings: [String: Any] = [
                        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                        AVSampleRateKey: 44100,
                        AVNumberOfChannelsKey: 1,
                        AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
                    ]

                    if isCT {
                        ctAudioRecorder = try AVAudioRecorder(url: url, settings: settings)

                        guard ctAudioRecorder?.prepareToRecord() == true else {
                            print("❌ CT prepareToRecord failed")
                            return
                        }

                        ctAudioRecorder?.record()
                        isCTRecording = true

                    } else {
                        audioRecorder = try AVAudioRecorder(url: url, settings: settings)

                        guard audioRecorder?.prepareToRecord() == true else {
                            print("❌ Tesla prepareToRecord failed")
                            return
                        }

                        audioRecorder?.record()
                        isRecording = true
                    }

                } catch {
                    print("❌ Recording failed: \(error)")
                }
            }
        }

        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission { permissionHandler($0) }
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission { permissionHandler($0) }
        }
    }

    private func stopRecording(isCT: Bool = false, name: String?) {

        let recorder = isCT ? ctAudioRecorder : audioRecorder
        recorder?.stop()

        guard let url = recorder?.url else {
            print("❌ No recorder URL")
            return
        }

        // SAFETY: Validate file size
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0

        guard fileSize > 500 else {
            print("❌ Recording failed: file too small or empty")
            return
        }

        // Update state
        if isCT {
            isCTRecording = false
            customCTSoundURL = url
            customCTSoundName = "cybertruckCustom.m4a"

            saveBookmark(for: url, key: "CustomCTSoundURL")
            UserDefaults.standard.set(customCTSoundName, forKey: "CustomCTSoundName")

            // SAFETY: Delay registration
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                SoundEngine.shared.registerCustomSound(name: customCTSoundName, url: url)
            }

            ctAudioRecorder = nil

        } else {
            isRecording = false
            customSoundURL = url
            customSoundName = "teslaCustom.m4a"

            saveBookmark(for: url, key: "CustomSoundURL")
            UserDefaults.standard.set(customSoundName, forKey: "CustomSoundName")

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                SoundEngine.shared.registerCustomSound(name: customSoundName, url: url)
            }

            audioRecorder = nil
        }
    }

    // MARK: - Sound Playback
    private func playCustomOrDefault() {
        guard iSoundOn else { return }

        if !customSoundName.isEmpty {
            SoundEngine.shared.play(customSoundName)
        } else {
            let sound = viewModel.t.isMultiple(of: celebrationMultiple) ? "tada" : "Tesla"
            SoundEngine.shared.play(sound)
        }
    }

    private func playCustomCTOrDefault() {
        guard iSoundOn else { return }

        if !customCTSoundName.isEmpty {
            SoundEngine.shared.play(customCTSoundName)
        } else {
            SoundEngine.shared.play("Cybertruck")
        }
    }

    // MARK: - Tap Handling
    private func handleTeslaTap() {

        if hapticsOn {
            if viewModel.t.isMultiple(of: celebrationMultiple) {
                notifyHaptic.notificationOccurred(.success)
            } else {
                heavyHaptic.impactOccurred(intensity: 1.0)
            }
        }

        viewModel.incrementCountForToday()
        playCustomOrDefault()
        currentImageIndex = (currentImageIndex + 1) % 19
    }

    // MARK: - Body
    var body: some View {
        ZStack {
            NavigationStack {
                VStack(spacing: 8) {
    // MARK: Main Content • Logo + Tesla Image + CT Image

                    Image("teslaLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .onTapGesture { showPreferences = true }

                    Image("tc.\(currentImageIndex)")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .onTapGesture { handleTeslaTap() }

//                    Spacer()

                    // NEW BIGGER CYBERTRUCK IMAGE
                    Image("ct")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 260)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if hapticsOn { heavyHaptic.impactOccurred(intensity: 1.0) }
                            viewModel.incrementCTForToday()
                            playCustomCTOrDefault()
                        }

//                    Spacer()
// MARK: Footer Texts, counts, Oops buttons, and History Link
                    HStack {
                        Spacer()
                        VStack(spacing: 6) {
                            Text("Teslas: \(viewModel.t)")
                                .foregroundColor(.red)
                                .onTapGesture {
                                    if hapticsOn { lightHaptic.impactOccurred() }
                                    if iSoundOn { SoundEngine.shared.play("ding") }
                                    viewModel.saveCounts()
                                    showAlert = true
                                }

                            Text("Oops")
                                .foregroundColor(.red)
                                .onTapGesture {
                                    if hapticsOn { heavyHaptic.impactOccurred(intensity: 1.0) }
                                    if iSoundOn { SoundEngine.shared.play("oops") }
                                    viewModel.decrementCountForToday()
                                }
                        }

                        Spacer()

                        VStack(spacing: 6) {
                            Text("CT: \(viewModel.ct)")
                                .foregroundColor(.green)

                            Text("Oops CT")
                                .foregroundColor(.red)
                                .onTapGesture {
                                    if hapticsOn { heavyHaptic.impactOccurred(intensity: 1.0) }

                                    if iSoundOn {
                                        let u = AVSpeechUtterance(string: "My mistake, not a Cybertruck!")
                                        u.voice = AVSpeechSynthesisVoice(language: "en-US")
                                        u.rate = 0.5
                                        speechSynthesizer.speak(u)
                                    }

                                    viewModel.decrementCTCountForToday()
                                }
                        }

                        Spacer()

                        NavigationLink("History") {
                            CountHistoryView(viewModel: viewModel)
                        }
                        .foregroundColor(.blue)

                        Spacer()
                    }
                }
                .alert("Success", isPresented: $showAlert) {
                    Button("OK") { }
                }
                .sheet(isPresented: $showPreferences) {
                    preferencesSheet
                }
            }

            if showSplash {
                Color(.systemBackground).ignoresSafeArea()
                Image("tc.0")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 400)
                    .padding()
            }
        }
        .onAppear {
            viewModel.loadCounts()

            celebrationMultiple = UserDefaults.standard.integer(forKey: "CelebrationMultiple")

            customSoundURL = loadBookmark(key: "CustomSoundURL")
            customSoundName = UserDefaults.standard.string(forKey: "CustomSoundName") ?? ""

            customCTSoundURL = loadBookmark(key: "CustomCTSoundURL")
            customCTSoundName = UserDefaults.standard.string(forKey: "CustomCTSoundName") ?? ""

            if let url = customSoundURL {
                SoundEngine.shared.registerCustomSound(name: customSoundName, url: url)
            }
            if let url = customCTSoundURL {
                SoundEngine.shared.registerCustomSound(name: customCTSoundName, url: url)
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation(.easeInOut(duration: 0.4)) {
                    showSplash = false
                }
            }
        }
    }

    // MARK: - Preferences Sheet
    private var preferencesSheet: some View {
        NavigationStack {
            Form {

                Section("Toggles") {
                    Toggle("Sound", isOn: $iSoundOn)
                    Toggle("Haptics", isOn: $hapticsOn)
                }

                Section("Custom Tesla Sound") {
                    if !customSoundName.isEmpty {
                        HStack {
                            Text("Current:")
                            Spacer()
                            Text(customSoundName).foregroundColor(.secondary)
                        }
                    } else {
                        Text("No custom sound set").foregroundColor(.secondary)
                    }

                    HStack(spacing: 16) {
                        Button(isRecording ? "Stop Recording" : "Record") {
                            if isRecording {
                                stopRecording(name: customSoundName)
                            } else {
                                beginRecording()
                            }
                        }
                        .buttonStyle(.borderedProminent)

                        if customSoundURL != nil {
                            Button("Play") {
                                if iSoundOn { SoundEngine.shared.play(customSoundName) }
                            }
                            Button("Remove", role: .destructive) {
                                customSoundURL = nil
                                customSoundName = ""
                                UserDefaults.standard.removeObject(forKey: "CustomSoundURL")
                                UserDefaults.standard.removeObject(forKey: "CustomSoundName")
                            }
                        }
                    }
                }

                Section("Custom Cybertruck Sound") {
                    if !customCTSoundName.isEmpty {
                        HStack {
                            Text("Current:")
                            Spacer()
                            Text(customCTSoundName).foregroundColor(.secondary)
                        }
                    } else {
                        Text("No custom CT sound set").foregroundColor(.secondary)
                    }

                    HStack(spacing: 16) {
                        Button(isCTRecording ? "Stop Recording" : "Record") {
                            if isCTRecording {
                                stopRecording(isCT: true, name: customCTSoundName)
                            } else {
                                beginRecording(isCT: true)
                            }
                        }
                        .buttonStyle(.borderedProminent)

                        if customCTSoundURL != nil {
                            Button("Play") {
                                if iSoundOn { SoundEngine.shared.play(customCTSoundName) }
                            }
                            Button("Remove", role: .destructive) {
                                customCTSoundURL = nil
                                customCTSoundName = ""
                                UserDefaults.standard.removeObject(forKey: "CustomCTSoundURL")
                                UserDefaults.standard.removeObject(forKey: "CustomCTSoundName")
                            }
                        }
                    }
                }
// MARK: sheet action showing Celebration count Override & explanation & Preferences close button
                Section("Override Quantity") {
                    Stepper(value: $celebrationMultiple, in: 1...500) {
                        HStack {
                            Text("Celebrate every")
                            Spacer()
                            Text("\(celebrationMultiple)")
                                .monospacedDigit()
                                .foregroundColor(.secondary)
                        }
                    }
                    Text("When Teslas reach a multiple of this number, 'tada' plays.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }

                Section {
                    Button("Close Preferences") { showPreferences = false }
                        .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Preferences")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        UserDefaults.standard.set(celebrationMultiple, forKey: "CelebrationMultiple")
                        saveBookmark(for: customSoundURL, key: "CustomSoundURL")
                        UserDefaults.standard.set(customSoundName, forKey: "CustomSoundName")
                        saveBookmark(for: customCTSoundURL, key: "CustomCTSoundURL")
                        UserDefaults.standard.set(customCTSoundName, forKey: "CustomCTSoundName")
                        showPreferences = false
                    }
                }
            }
        }
    }
}

// MARK: - Preview
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}

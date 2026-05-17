//
//  ContentView.swift
//  Tesla Counter
//
//  FINAL VERSION — LOCKED LAYOUT + BULLETPROOF STORAGE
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

    // MARK: - SYSTEM STORAGE (Managed completely by SwiftUI ecosystem)
    @AppStorage("CustomSoundName") private var customSoundName: String = ""
    @AppStorage("CustomCTSoundName") private var customCTSoundName: String = ""
    
    @State private var isCustomTeslaAvailable = false
    @State private var isCustomCTAvailable = false

    @State private var audioRecorder: AVAudioRecorder?
    @State private var ctAudioRecorder: AVAudioRecorder?
    @State private var isRecording = false
    @State private var isCTRecording = false

    @State private var customAudioPlayer: AVAudioPlayer?
    @State private var speechSynthesizer = AVSpeechSynthesizer()

    // MARK: - Haptics
    private let lightHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let heavyHaptic = UIImpactFeedbackGenerator(style: .heavy)
    private let notifyHaptic = UINotificationFeedbackGenerator()

    // MARK: - Helpers
    private func documentsDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private func getTeslaURL() -> URL {
        documentsDirectory().appendingPathComponent("teslaCustom.m4a")
    }

    private func getCTURL() -> URL {
        documentsDirectory().appendingPathComponent("cybertruckCustom.m4a")
    }

    private func updateFileAvailability() {
        isCustomTeslaAvailable = FileManager.default.fileExists(atPath: getTeslaURL().path)
        isCustomCTAvailable = FileManager.default.fileExists(atPath: getCTURL().path)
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

                    let url = isCT ? getCTURL() : getTeslaURL()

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
                        guard ctAudioRecorder?.prepareToRecord() == true else { return }
                        ctAudioRecorder?.record()
                        isCTRecording = true
                    } else {
                        audioRecorder = try AVAudioRecorder(url: url, settings: settings)
                        guard audioRecorder?.prepareToRecord() == true else { return }
                        audioRecorder?.record()
                        isRecording = true
                    }

                    updateFileAvailability()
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

        guard let url = recorder?.url else { return }

        let fileSize = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        guard fileSize > 500 else {
            print("❌ Recording too small")
            return
        }

        DispatchQueue.main.async {
            if isCT {
                self.isCTRecording = false
                self.customCTSoundName = "Custom Cybertruck Recording"
                self.ctAudioRecorder = nil
            } else {
                self.isRecording = false
                self.customSoundName = "Custom Tesla Recording"
                self.audioRecorder = nil
            }
            
            // Allow thread to finish writing before evaluating presence flags
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.updateFileAvailability()
            }
        }
    }

    // MARK: - Sound Playback
    private func playCustomOrDefault() {
        guard iSoundOn else { return }
        let url = getTeslaURL()

        if FileManager.default.fileExists(atPath: url.path) {
            do {
                customAudioPlayer = try AVAudioPlayer(contentsOf: url)
                customAudioPlayer?.play()
            } catch {
                let sound = viewModel.t.isMultiple(of: celebrationMultiple) ? "tada" : "Tesla"
                SoundEngine.shared.play(sound)
            }
        } else {
            let sound = viewModel.t.isMultiple(of: celebrationMultiple) ? "tada" : "Tesla"
            SoundEngine.shared.play(sound)
        }
    }

    private func playCustomCTOrDefault() {
        guard iSoundOn else { return }
        let url = getCTURL()

        if FileManager.default.fileExists(atPath: url.path) {
            do {
                customAudioPlayer = try AVAudioPlayer(contentsOf: url)
                customAudioPlayer?.play()
            } catch {
                SoundEngine.shared.play("Cybertruck")
            }
        } else {
            SoundEngine.shared.play("Cybertruck")
        }
    }
    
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
                    
                    // TOP ROW: Custom logo size cluster layout (No Spacer below)
                    Image("teslaLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxHeight: 80)
                        .padding(.top, 10)
                        .onTapGesture {
                            updateFileAvailability()
                            showPreferences = true
                        }

                    // MIDDLE MAIN CONTENT: Center view layout container
                    Image("tc.\(currentImageIndex)")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .onTapGesture { handleTeslaTap() }

//                    Spacer()

                    // BOTTOM CONTENT: Locked layout footer elements
                    VStack(spacing: 12) {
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
                    .padding(.bottom, 4)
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
            updateFileAvailability()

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
                    if isCustomTeslaAvailable && !customSoundName.isEmpty {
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
                                stopRecording(isCT: false, name: customSoundName)
                            } else {
                                beginRecording()
                            }
                        }
                        .buttonStyle(.borderedProminent)

                        if isCustomTeslaAvailable {
                            Button("Play") {
                                playCustomOrDefault()
                            }
                            Button("Remove", role: .destructive) {
                                let url = getTeslaURL()
                                try? FileManager.default.removeItem(at: url)
                                customSoundName = "" // Handled safely here instead
                                updateFileAvailability()
                            }
                        }
                    }
                }

                Section("Custom Cybertruck Sound") {
                    if isCustomCTAvailable && !customCTSoundName.isEmpty {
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

                        if isCustomCTAvailable {
                            Button("Play") {
                                playCustomCTOrDefault()
                            }
                            Button("Remove", role: .destructive) {
                                let url = getCTURL()
                                try? FileManager.default.removeItem(at: url)
                                customCTSoundName = "" // Handled safely here instead
                                updateFileAvailability()
                            }
                        }
                    }
                }

                Section("Change Celebration @ CountMultiple") {
                    Stepper(value: $celebrationMultiple, in: 1...100) {
                        HStack {
                            Text("Celebrate every")
                            Spacer()
                            Text("\(celebrationMultiple)")
                                .monospacedDigit()
                                .foregroundColor(.secondary)
                        }
                    }
                    Text("When count for Teslas reach a multiple of this number, 'tada' plays.")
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
                        showPreferences = false
                    }
                }
            }
        }
    }
}

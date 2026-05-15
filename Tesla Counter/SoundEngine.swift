//
//  SoundEngine.swift
//  Tesla Counter
//
//  Created by Mark Leonard on 5/15/2026.
//


import Foundation
import AVFoundation

final class SoundEngine: ObservableObject {

    static let shared = SoundEngine()

    private var player: AVAudioPlayer?
    private var cache: [String: URL] = [:]

    private init() {
        preloadBuiltInSounds()
    }

    // MARK: - Preload built-in sounds
    private func preloadBuiltInSounds() {
        let names = ["Tesla", "tada", "oops", "ding", "Cybertruck"]

        for name in names {
            if let url = Bundle.main.url(forResource: name, withExtension: "mp3", subdirectory: "Sounds") ??
                         Bundle.main.url(forResource: name, withExtension: "mp3") {
                cache[name] = url
            }
        }
    }

    // MARK: - Register custom sounds
    func registerCustomSound(name: String, url: URL) {
        cache[name] = url
    }

    // MARK: - Play sound
    func play(_ name: String) {
        guard let url = cache[name] else {
            print("Sound not found: \(name)")
            return
        }

        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
            player?.play()
        } catch {
            print("Error playing sound \(name): \(error)")
        }
    }
}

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
    private var teslaBoostPlayer: AVAudioPlayer?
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

        if name == "Tesla" {
            playTeslaLouder(url)
            return
        }

        stopTeslaBoostIfNeeded()

        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
            player?.play()
        } catch {
            print("Error playing sound \(name): \(error)")
        }
    }

    // Play Tesla through two synchronized players for a safe loudness increase.
    private func playTeslaLouder(_ url: URL) {
        stopTeslaBoostIfNeeded()

        do {
            let main = try AVAudioPlayer(contentsOf: url)
            let boost = try AVAudioPlayer(contentsOf: url)

            main.volume = 1.0
            boost.volume = 0.85

            main.prepareToPlay()
            boost.prepareToPlay()

            player = main
            teslaBoostPlayer = boost

            player?.play()
            teslaBoostPlayer?.play()
        } catch {
            print("Error boosted playback for Tesla: \(error)")

            // Fallback to single-player mode so Tesla still always makes sound.
            do {
                player = try AVAudioPlayer(contentsOf: url)
                player?.prepareToPlay()
                player?.play()
            } catch {
                print("Error fallback playback for Tesla: \(error)")
            }
        }
    }

    private func stopTeslaBoostIfNeeded() {
        teslaBoostPlayer?.stop()
        teslaBoostPlayer = nil
    }
}

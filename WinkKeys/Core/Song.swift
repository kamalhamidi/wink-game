import Foundation

struct Note: Equatable, Sendable {
    let midi: Int
    let beats: Double

    /// Parses `note:beats`, for example `C4`, `D#5` or `G4:2`. The default length is 1 beat.
    init?(_ token: String) {
        let parts = token.split(separator: ":")
        guard let name = parts.first, parts.count <= 2, let letter = name.first,
              let semitone = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11][letter]
        else { return nil }
        let rest = name.dropFirst()
        let isSharp = rest.first == "#"
        guard let octave = Int(isSharp ? rest.dropFirst() : rest) else { return nil }
        if parts.count == 2 {
            guard let length = Double(parts[1]), length > 0 else { return nil }
            beats = length
        } else {
            beats = 1
        }
        midi = (octave + 1) * 12 + semitone + (isSharp ? 1 : 0)
    }
}

struct Song: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let composer: String
    let notes: [Note]

    init(id: String, title: String, composer: String, melody: String) {
        self.id = id
        self.title = title
        self.composer = composer
        notes = melody.split(whereSeparator: \.isWhitespace).compactMap { Note(String($0)) }
    }

    static let twinkle = Song(
        id: "twinkle", title: "Twinkle Twinkle", composer: "Traditional",
        melody: """
        C4 C4 G4 G4 A4 A4 G4:2 F4 F4 E4 E4 D4 D4 C4:2 G4 G4 F4 F4 E4 E4 D4:2
        G4 G4 F4 F4 E4 E4 D4:2 C4 C4 G4 G4 A4 A4 G4:2 F4 F4 E4 E4 D4 D4 C4:2
        """)

    static let odeToJoy = Song(
        id: "ode", title: "Ode to Joy", composer: "Beethoven",
        melody: """
        E4 E4 F4 G4 G4 F4 E4 D4 C4 C4 D4 E4 E4:2 D4:2
        E4 E4 F4 G4 G4 F4 E4 D4 C4 C4 D4 E4 D4:2 C4:2
        """)

    static let furElise = Song(
        id: "elise", title: "Für Elise", composer: "Beethoven",
        melody: """
        E5 D#5 E5 D#5 E5 B4 D5 C5 A4:2 C4 E4 A4 B4:2 E4 G#4 B4 C5:2 E4
        E5 D#5 E5 D#5 E5 B4 D5 C5 A4:2 C4 E4 A4 B4:2 E4 C5 B4 A4:3
        """)

    static let all = [twinkle, odeToJoy, furElise]
}

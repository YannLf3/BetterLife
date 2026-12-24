import Foundation

/// Une séance lue dans Santé, quelle que soit l'app qui l'a enregistrée.
public struct SportSession: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var date: Date
    public var minutes: Double
    public var name: String
    public var symbol: String
    public var calories: Double?

    public init(id: UUID, date: Date, minutes: Double, name: String, symbol: String, calories: Double?) {
        self.id = id
        self.date = date
        self.minutes = minutes
        self.name = name
        self.symbol = symbol
        self.calories = calories
    }
}

import BetterLifeKit
import SwiftData
import SwiftUI

struct HabitsView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \Habit.order) private var habits: [Habit]
    @Query private var logs: [HabitLog]
    @Query(sort: \JournalEntry.date, order: .reverse) private var journal: [JournalEntry]
    @State private var editedHabit: HabitDraft?
    @State private var editedNote: NoteDraft?

    private var today: Date { Calendar.betterLife.startOfDay(for: .now) }

    var body: some View {
        NavigationStack {
            List {
                Section { WaterRow() } header: { if model.settings.demoMode { DemoBadge() } }

                Section("Habitudes du jour") {
                    ForEach(habits.filter(\.isActive)) { habit in
                        HabitRow(habit: habit, value: value(habit)) { model.setHabit(habit.id, value: $0) }
                            .swipeActions { Button("Modifier") { editedHabit = HabitDraft(habit) }.tint(.blue) }
                            .contextMenu { Button("Modifier", systemImage: "pencil") { editedHabit = HabitDraft(habit) } }
                    }
                    Button("Nouvelle habitude", systemImage: "plus") { editedHabit = HabitDraft() }
                }

                let paused = habits.filter { !$0.isActive }
                if !paused.isEmpty {
                    Section("En pause") {
                        ForEach(paused) { habit in
                            Button { editedHabit = HabitDraft(habit) } label: { Label(habit.name, systemImage: habit.symbol) }
                        }
                    }
                }

                Section {
                    LabeledContent("État d'esprit (24 h)", value: moodText(model.todayMetrics?.mood) ?? "Pas noté")
                    Button("Écrire une note", systemImage: "square.and.pencil") { editedNote = NoteDraft() }
                    ForEach(journal) { entry in
                        Button { editedNote = NoteDraft(entry) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.text).lineLimit(4)
                                HStack {
                                    Text(entry.date.formatted(.dateTime.weekday().day().month().hour().minute().locale(.french)))
                                    if let mood = moodText(mood(on: entry.date)) { Text("· \(mood)") }
                                }
                                .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        offsets.map { journal[$0] }.forEach(model.context.delete)
                        model.saveChanges()
                    }
                } header: {
                    Text("Journal")
                } footer: {
                    Text("L'état d'esprit se note dans l'app Pleine conscience de la montre ou dans Santé.")
                }
            }
            .navigationTitle("Habitudes")
            .toolbar { NavigationLink { BadgesView() } label: { Label("Badges et niveau", systemImage: "trophy") } }
            .sheet(item: $editedHabit) { HabitEditor(draft: $0, nextOrder: (habits.last?.order ?? -1) + 1) }
            .sheet(item: $editedNote) { NoteEditor(draft: $0) }
        }
    }

    private func value(_ habit: Habit) -> Double {
        let key = HabitLog.key(habit.id, today)
        return logs.first { $0.key == key }?.value ?? 0
    }

    private func mood(on date: Date) -> Double? {
        let day = Calendar.betterLife.startOfDay(for: date)
        return model.metrics.first { $0.day == day }?.mood
    }

    private func moodText(_ valence: Double?) -> String? {
        guard let valence else { return nil }
        return switch valence {
        case ..<(-0.4): "désagréable"
        case ..<(-0.1): "plutôt désagréable"
        case ..<0.1: "neutre"
        case ..<0.4: "plutôt agréable"
        default: "agréable"
        }
    }
}

private struct HabitRow: View {
    let habit: Habit
    let value: Double
    let onChange: (Double) -> Void

    var body: some View {
        let done = value >= habit.goal
        HStack {
            Image(systemName: habit.symbol).foregroundStyle(.purple).frame(width: 28)
            if habit.isBoolean {
                Toggle(habit.name, isOn: Binding(get: { done }, set: { onChange($0 ? habit.goal : 0) }))
            } else {
                Stepper {
                    VStack(alignment: .leading) {
                        Text(habit.name)
                        Text("\(value.french(1)) / \(habit.goal.french(1)) \(habit.unit)")
                            .font(.subheadline).foregroundStyle(done ? .green : .secondary)
                    }
                } onIncrement: { onChange(value + step) } onDecrement: { onChange(value - step) }
            }
        }
    }

    /// Un quart de l'objectif, arrondi : 5 min pour 20 min de lecture.
    private var step: Double { max(1, (habit.goal / 4).rounded()) }
}

struct HabitDraft: Identifiable {
    var id = UUID()
    var name = ""
    var symbol = "star.fill"
    var isBoolean = true
    var goal = 10.0
    var unit = ""
    var isActive = true
    var isNew = true

    init() {}
    init(_ habit: Habit) {
        id = habit.id
        name = habit.name
        symbol = habit.symbol
        isBoolean = habit.isBoolean
        goal = habit.isBoolean ? 10 : habit.goal
        unit = habit.unit
        isActive = habit.isActive
        isNew = false
    }
}

private struct HabitEditor: View {
    @State var draft: HabitDraft
    let nextOrder: Int
    @State private var confirmDelete = false
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private static let symbols: [(String, String)] = [
        ("star.fill", "Étoile"), ("book.fill", "Livre"), ("figure.walk", "Marche"), ("leaf.fill", "Feuille"), ("bed.double.fill", "Lit"),
        ("fork.knife", "Repas"), ("cup.and.saucer.fill", "Tasse"), ("pills.fill", "Compléments"), ("music.note", "Musique"),
        ("paintbrush.fill", "Pinceau"), ("phone.fill", "Téléphone"), ("house.fill", "Maison"), ("sun.max.fill", "Soleil"),
        ("moon.fill", "Lune"), ("iphone.slash", "Sans écran")
    ]

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nom", text: $draft.name)
                Section("Type") {
                    Picker("Type", selection: $draft.isBoolean) {
                        Text("Oui / non").tag(true)
                        Text("Quantité").tag(false)
                    }
                    .pickerStyle(.segmented)
                    if !draft.isBoolean {
                        LabeledContent("Objectif") {
                            TextField("Objectif", value: $draft.goal, format: .number.locale(.french)).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        }
                        LabeledContent("Unité") { TextField("min, pages…", text: $draft.unit).multilineTextAlignment(.trailing) }
                    }
                }
                Section("Icône") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))], spacing: 10) {
                        ForEach(Self.symbols, id: \.0) { symbol, label in
                            Button { draft.symbol = symbol } label: {
                                Image(systemName: symbol).font(.title3).frame(width: 46, height: 46)
                                    .background(draft.symbol == symbol ? Color.accentColor.opacity(0.25) : .clear, in: .circle)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(label)
                            .accessibilityAddTraits(draft.symbol == symbol ? .isSelected : [])
                        }
                    }
                }
                if !draft.isNew {
                    Section {
                        Toggle("Active", isOn: $draft.isActive)
                        Button("Supprimer l'habitude", role: .destructive) { confirmDelete = true }
                    } footer: {
                        Text("Mettre en pause garde l'historique.")
                    }
                }
            }
            .navigationTitle("Habitude")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: save)
                        .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty || (!draft.isBoolean && draft.goal <= 0))
                }
            }
            .confirmationDialog("Supprimer cette habitude et son historique ?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive, action: delete)
            }
        }
    }

    private func save() {
        let id = draft.id
        let goal = draft.isBoolean ? 1 : draft.goal
        let unit = draft.isBoolean ? "" : draft.unit
        if let habit = try? model.context.fetch(FetchDescriptor<Habit>(predicate: #Predicate { $0.id == id })).first {
            habit.name = draft.name
            habit.symbol = draft.symbol
            habit.isBoolean = draft.isBoolean
            habit.goal = goal
            habit.unit = unit
            habit.isActive = draft.isActive
        } else {
            model.context.insert(Habit(id: id, name: draft.name, symbol: draft.symbol, isBoolean: draft.isBoolean, goal: goal, unit: unit, order: nextOrder))
        }
        model.saveChanges()
        dismiss()
    }

    private func delete() {
        let id = draft.id
        do {
            try model.context.delete(model: HabitLog.self, where: #Predicate { $0.habitID == id })
            try model.context.delete(model: Habit.self, where: #Predicate { $0.id == id })
        } catch { model.errorMessage = error.localizedDescription }
        model.saveChanges()
        dismiss()
    }
}

struct NoteDraft: Identifiable {
    var id = UUID()
    var text = ""
    init() {}
    init(_ entry: JournalEntry) {
        id = entry.id
        text = entry.text
    }
}

private struct NoteEditor: View {
    @State var draft: NoteDraft
    @FocusState private var isFocused: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TextEditor(text: $draft.text)
                .focused($isFocused)
                .padding()
                .navigationTitle("Note")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Enregistrer", action: save).disabled(draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .onAppear { isFocused = true }
        }
    }

    private func save() {
        let id = draft.id
        if let entry = try? model.context.fetch(FetchDescriptor<JournalEntry>(predicate: #Predicate { $0.id == id })).first {
            entry.text = draft.text
        } else {
            model.context.insert(JournalEntry(id: id, text: draft.text))
        }
        model.saveChanges()
        dismiss()
    }
}

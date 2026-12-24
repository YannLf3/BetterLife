import BetterLifeKit
import SwiftData
import SwiftUI

struct HabitDetailView: View {
    let habit: Habit
    let onEdit: () -> Void
    @Query private var logs: [HabitLog]
    @State private var month = Calendar.betterLife.dateInterval(of: .month, for: .now)?.start ?? .now

    static func doneDays(_ habit: Habit, _ logs: [HabitLog]) -> [Date] {
        logs.filter { $0.habitID == habit.id && $0.value >= habit.goal }.map(\.day)
    }

    var body: some View {
        let calendar = Calendar.betterLife
        let days = Self.doneDays(habit, logs)
        let done = Set(days.map { calendar.startOfDay(for: $0) })
        TilePage(glow: Theme.habits) {
            Card {
                TileTitle(habit.name, symbol: habit.symbol, color: Theme.habits)
                HStack {
                    Stat(title: "Série en cours", value: "\(HabitStats.currentStreak(days)) j", color: Theme.mind)
                    Stat(title: "Meilleure série", value: "\(HabitStats.bestStreak(days)) j")
                    Stat(title: "Total", value: "\(done.count) j")
                }
            }
            Card {
                HStack {
                    Button("Mois précédent", systemImage: "chevron.left") { move(-1) }
                    Spacer()
                    Text(month.formatted(.dateTime.month(.wide).year().locale(.french)).capitalized).font(.system(.headline, design: .rounded))
                    Spacer()
                    Button("Mois suivant", systemImage: "chevron.right") { move(1) }.disabled(calendar.isDate(month, equalTo: .now, toGranularity: .month))
                }
                .labelStyle(.iconOnly)
                calendarGrid(done)
            }
        }
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Modifier", action: onEdit) }
    }

    private func calendarGrid(_ done: Set<Date>) -> some View {
        let calendar = Calendar.betterLife
        let count = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        // Cases vides avant le 1er : la semaine commence un lundi.
        let blanks = calendar.daysBetween(calendar.startOfWeek(for: month), month)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
            ForEach(Array("LMMJVSD".enumerated()), id: \.offset) { Text(String($0.element)).font(.caption2.weight(.semibold)).foregroundStyle(.secondary) }
            ForEach(0..<(blanks + count), id: \.self) { index in
                if index < blanks { Color.clear } else {
                    let day = calendar.day(index - blanks, from: month)
                    let isDone = done.contains(day)
                    Text("\(index - blanks + 1)").font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(isDone ? .black : day > .now ? Color.white.opacity(0.25) : .white)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(isDone ? AnyShapeStyle(Theme.habits.gradient) : AnyShapeStyle(.white.opacity(0.05)), in: .circle)
                        .overlay { if calendar.isDateInToday(day) { Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1.5) } }
                        .accessibilityLabel(day.formatted(.dateTime.day().month(.wide).locale(.french)))
                        .accessibilityValue(isDone ? "fait" : "pas fait")
                }
            }
        }
    }

    private func move(_ months: Int) {
        month = Calendar.betterLife.date(byAdding: .month, value: months, to: month) ?? month
    }
}

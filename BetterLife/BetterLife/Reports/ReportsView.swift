import BetterLifeKit
import SwiftData
import SwiftUI

struct ReportsView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \WeeklyReport.weekStart, order: .reverse) private var reports: [WeeklyReport]

    var body: some View {
        List {
            if model.settings.demoMode, let text = model.demoReport {
                Section("Semaine dernière") {
                    DemoBadge()
                    Text(text)
                }
            }
            ForEach(reports) { report in
                Section {
                    Text(report.text).textSelection(.enabled)
                } header: {
                    Text("Semaine du \(report.weekStart.formatted(.dateTime.day().month(.wide).year().locale(.french)))")
                } footer: {
                    Text(report.isAI ? "Rédigé sur ton iPhone par Apple Intelligence. Peut contenir des erreurs." : "Bilan calculé par règles.")
                }
            }
        }
        .overlay {
            if reports.isEmpty, !model.settings.demoMode {
                ContentUnavailableView("Pas encore de bilan", systemImage: "text.document",
                                       description: Text("Le premier arrive lundi, à l'ouverture de l'app."))
            }
        }
        .navigationTitle("Bilans")
        .navigationBarTitleDisplayMode(.inline)
    }
}

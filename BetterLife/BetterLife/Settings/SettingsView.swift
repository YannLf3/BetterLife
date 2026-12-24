import BetterLifeKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var exported: ExportedFiles?
    @State private var isImporting = false
    @State private var importDone = false
    @State private var isChoosingFolder = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            ThemedList {
                Section("Objectifs") { GoalFields(settings: $model.settings) }

                Section {
                    ForEach(SubscoreKind.allCases) { kind in
                        VStack(alignment: .leading) {
                            LabeledContent { Text("\(share(kind)) %").monospacedDigit() } label: {
                                Label { Text(kind.title) } icon: { Image(systemName: kind.symbol).foregroundStyle(kind.color) }
                            }
                            Slider(value: $model.settings.weights[kind], in: 0...100, step: 5) { Text("Poids \(kind.title)") }.tint(kind.color)
                        }
                    }
                    NavigationLink("Score personnalisé") { ScoreTuningView() }
                    Button("Rétablir les poids par défaut") { model.settings.weights = ScoreWeights() }
                } header: {
                    Text("Poids du score")
                } footer: {
                    Text("Les pourcentages sont ramenés à un total de 100.")
                }

                ReminderSection(reminders: $model.settings.reminders)

                Section {
                    TrainingDaysPicker(days: $model.settings.trainingDays)
                    Toggle("Annonces vocales", isOn: $model.settings.voiceEnabled)
                } header: {
                    Text("Jours de sport")
                } footer: {
                    Text("Le programme et le conseil du jour suivent ces jours.")
                }

                Section {
                    Button("Exporter mes données", systemImage: "square.and.arrow.up") {
                        do { exported = ExportedFiles(urls: try model.exportFiles()) } catch { model.errorMessage = "Export impossible : \(error.localizedDescription)" }
                    }
                    Button("Importer une sauvegarde", systemImage: "square.and.arrow.down") { isImporting = true }
                } header: {
                    Text("Données")
                } footer: {
                    Text("L'export contient tes données de santé : partage-le avec prudence. L'import complète tes données sans rien supprimer.")
                }

                backupSection

                Section {
                    Toggle("Mode démo", isOn: $model.settings.demoMode)
                } footer: {
                    Text("Affiche des données fictives. Tes vraies données ne sont pas touchées.")
                }

                Section {
                    NavigationLink("Confidentialité") { PrivacyView() }
                    Text("BetterLife ne donne pas de conseil médical. Rien n'est envoyé à un serveur.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Réglages")
            .sheet(item: $exported) { ShareSheet(items: $0.urls) }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
                do {
                    try model.importBackup(from: result.get())
                    importDone = true
                } catch { model.errorMessage = "Import impossible : ce fichier n'est pas une sauvegarde BetterLife valide." }
            }
            .alert("Sauvegarde importée", isPresented: $importDone) { Button("OK") {} }
        }
    }

    /// Section à part : un seul sélecteur de fichiers par vue.
    private var backupSection: some View {
        Section {
            if let name = model.backup.name {
                LabeledContent("Dossier", value: name)
                LabeledContent("Dernière sauvegarde", value: model.backup.isWriting ? "en cours…" : model.backup.lastDate.map {
                    $0.formatted(.dateTime.day().month().hour().minute().locale(.french))
                } ?? "jamais")
                if let error = model.backup.lastError { Text(error).font(.footnote).foregroundStyle(.red) }
                Button("Sauvegarder maintenant") { Task { await model.runBackupIfDue(force: true) } }.disabled(model.backup.isWriting || model.settings.demoMode)
                Button("Changer de dossier") { isChoosingFolder = true }
                Button("Arrêter la sauvegarde automatique", role: .destructive) { model.backup.stop() }
            } else {
                Button("Choisir un dossier", systemImage: "folder.badge.plus") { isChoosingFolder = true }
            }
        } header: {
            Text("Sauvegarde automatique")
        } footer: {
            Text("Une fois par semaine, à l'ouverture de l'app. Les 8 dernières sont gardées. Elle contient tes séances, tes notes, tes habitudes, tes réponses du soir et tes réglages, sans les mesures lues dans Santé. Le fichier n'est pas chiffré par BetterLife.")
        }
        .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
            do {
                try model.backup.choose(result.get())
                Task { await model.runBackupIfDue(force: true) }
            } catch { model.errorMessage = "Dossier inutilisable : \(error.localizedDescription)" }
        }
    }

    private func share(_ kind: SubscoreKind) -> Int {
        let weights = model.settings.weights
        let sum = SubscoreKind.allCases.reduce(0) { $0 + weights[$1] }
        return sum > 0 ? Int((weights[kind] / sum * 100).rounded()) : 0
    }
}

struct GoalFields: View {
    @Binding var settings: AppSettings
    var body: some View {
        Stepper("Sommeil : \(settings.sleepGoalHours.hoursText)", value: $settings.sleepGoalHours, in: 5...11, step: 0.25)
        Stepper("Eau : \(settings.waterGoalLiters.french(2)) L", value: $settings.waterGoalLiters, in: 0.5...5, step: 0.25)
        Stepper("Sport : \(settings.weeklySessionsGoal) séance\(settings.weeklySessionsGoal > 1 ? "s" : "") / semaine", value: $settings.weeklySessionsGoal, in: 1...7)
    }
}

struct TrainingDaysPicker: View {
    @Binding var days: Set<Int>

    var body: some View {
        HStack {
            // Lundi (2) à dimanche (1).
            ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                let isOn = days.contains(day)
                Button { if isOn { days.remove(day) } else { days.insert(day) } } label: {
                    Text(["D", "L", "M", "M", "J", "V", "S"][day - 1])
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(isOn ? .black : .secondary)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(isOn ? AnyShapeStyle(Theme.load.gradient) : AnyShapeStyle(.white.opacity(0.08)), in: .rect(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(["Dimanche", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi"][day - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

private struct ReminderSection: View {
    @Binding var reminders: ReminderSettings
    @State private var isDenied = false

    var body: some View {
        Section {
            Toggle("Eau", isOn: $reminders.waterEnabled)
            if reminders.waterEnabled {
                Stepper("De \(reminders.waterStartHour) h", value: $reminders.waterStartHour, in: 5...reminders.waterEndHour)
                Stepper("À \(reminders.waterEndHour) h", value: $reminders.waterEndHour, in: reminders.waterStartHour...23)
                Stepper("Toutes les \(reminders.waterIntervalHours) h", value: $reminders.waterIntervalHours, in: 1...6)
            }
            Toggle("Poser les écrans", isOn: $reminders.bedtimeEnabled)
            if reminders.bedtimeEnabled { DatePicker("Heure du rappel", selection: time($reminders.bedtimeMinutes), displayedComponents: .hourAndMinute) }
            Toggle("Noter mon humeur le soir", isOn: $reminders.moodEnabled)
            if reminders.moodEnabled { DatePicker("Heure du rappel", selection: time($reminders.moodMinutes), displayedComponents: .hourAndMinute) }
            Toggle("Séance prévue", isOn: $reminders.workoutEnabled)
            if reminders.workoutEnabled { DatePicker("Heure du rappel", selection: time($reminders.workoutMinutes), displayedComponents: .hourAndMinute) }
            Toggle("Bilan du lundi", isOn: $reminders.weeklyReportEnabled)
        } header: {
            Text("Rappels")
        } footer: {
            if isDenied {
                Text("Les notifications sont bloquées : active-les dans Réglages > Apps > BetterLife.").foregroundStyle(.red)
            } else {
                Text("Les rappels d'eau s'arrêtent quand l'objectif du jour est atteint. Règle « Poser les écrans » 30 min avant ton coucher.")
            }
        }
        .onChange(of: reminders) {
            guard reminders.waterEnabled || reminders.bedtimeEnabled || reminders.moodEnabled || reminders.workoutEnabled || reminders.weeklyReportEnabled else { return }
            Task { isDenied = !(await NotificationScheduler.requestAuthorization()) }
        }
    }

    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        let calendar = Calendar.betterLife
        return Binding {
            calendar.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: .now) ?? .now
        } set: {
            let parts = calendar.dateComponents([.hour, .minute], from: $0)
            minutes.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }
}

private struct ExportedFiles: Identifiable {
    let id = UUID()
    let urls: [URL]
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [URL]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

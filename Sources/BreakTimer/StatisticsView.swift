import Charts
import SwiftUI

@MainActor
struct StatisticsView: View {
    let controller: BreakController

    @State private var anchor: Date = .now
    @State private var period: StatisticsPeriod = .week

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        calendar.locale = Locale(identifier: "de_DE")
        return calendar
    }

    var body: some View {
        VisibleClock(ticking: true, interval: 60) { now in
            content(at: now)
        }
        .frame(minWidth: 640, minHeight: 580)
        .background(AppTheme.background)
        .tint(AppTheme.accent)
        .environment(\.locale, Locale(identifier: "de_DE"))
    }

    private func content(at now: Date) -> some View {
        let interval = selectedInterval
        let days = learningDays(in: interval, at: now)
        let pastDays = days.filter { $0.date <= calendar.startOfDay(for: now) }

        return VStack(alignment: .leading, spacing: 20) {
            header
            summaries(at: now)
            periodNavigation(at: now)
            chart(days: days, interval: interval)
            dayList(days: pastDays)
        }
        .padding(24)
    }

    private var header: some View {
        HStack(alignment: .top) {
            Text("Lernstatistik")
                .font(.title2.weight(.semibold))
            Spacer()
            Button(action: controller.exportStatistics) {
                Label("CSV exportieren", systemImage: "square.and.arrow.up")
            }
            .help("Die gespeicherten Tageswerte als CSV-Datei sichern")
        }
    }

    private func summaries(at now: Date) -> some View {
        let week = calendar.dateInterval(of: .weekOfYear, for: now)!
        let today = calendar.startOfDay(for: now)
        let lastSevenStart = calendar.date(byAdding: .day, value: -6, to: today)!
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        let lastSeven = DateInterval(start: lastSevenStart, end: tomorrow)

        return HStack(spacing: 12) {
            LearningSummaryTile(
                title: "Heute",
                seconds: controller.learningSeconds(on: now, at: now),
                symbol: "sun.max",
                emphasized: true
            )
            LearningSummaryTile(
                title: "Diese Woche",
                seconds: total(in: week, at: now),
                symbol: "calendar"
            )
            LearningSummaryTile(
                title: "Letzte 7 Tage",
                seconds: total(in: lastSeven, at: now),
                symbol: "clock.arrow.circlepath"
            )
        }
    }

    private func periodNavigation(at now: Date) -> some View {
        HStack(spacing: 12) {
            Picker("Zeitraum", selection: $period) {
                ForEach(StatisticsPeriod.allCases) { period in
                    Text(period.title).tag(period)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 170)

            Spacer()

            Button {
                anchor = now
            } label: {
                Text("Aktuell")
            }
            .disabled(isCurrentPeriod(at: now))

            HStack(spacing: 4) {
                Button {
                    movePeriod(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                }
                .accessibilityLabel(period == .week ? "Vorherige Woche" : "Vorheriger Monat")

                Button {
                    movePeriod(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                }
                .accessibilityLabel(period == .week ? "Nächste Woche" : "Nächster Monat")
                .disabled(isCurrentPeriod(at: now))
            }
        }
    }

    private func chart(days: [LearningDay], interval: DateInterval) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(periodTitle(for: interval))
                        .font(.headline)
                    Text(period == .week ? "Montag bis Sonntag" : "Lernzeit pro Kalendertag")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(DurationText.hoursAndMinutes(days.reduce(0) { $0 + $1.seconds }))
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.accent)
                    .accessibilityLabel("Gesamt im gewählten Zeitraum")
                    .accessibilityValue(DurationText.hoursAndMinutes(days.reduce(0) { $0 + $1.seconds }))
            }

            Chart(days) { day in
                BarMark(
                    x: .value("Datum", day.date, unit: .day),
                    y: .value("Lernzeit in Stunden", day.seconds / 3_600)
                )
                .foregroundStyle(AppTheme.accent)
                .cornerRadius(3)
                .accessibilityLabel(day.date.formatted(.dateTime.day().month(.wide).year()))
                .accessibilityValue(DurationText.hoursAndMinutes(day.seconds))
            }
            .chartXScale(domain: interval.start...interval.end)
            .chartYScale(domain: 0...max(1, (days.map(\.seconds).max() ?? 0) / 3_600 * 1.15))
            .chartXAxis {
                AxisMarks(values: axisDates(in: days)) {
                    AxisTick()
                    if period == .week {
                        AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                    } else {
                        AxisValueLabel(format: .dateTime.day())
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let hours = value.as(Double.self) {
                            Text(hours, format: .number.precision(.fractionLength(0...1)))
                        }
                    }
                }
            }
            .chartYAxisLabel("Stunden", position: .leading)
            .frame(height: 140)
            .accessibilityLabel("Tägliche Lernzeit als Balkendiagramm")
        }
        .padding(18)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
    }

    private func dayList(days: [LearningDay]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Nach Datum")
                    .font(.headline)
                Spacer()
                Text("Inklusive Tage ohne Lernzeit")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(days.reversed()) { day in
                        LearningDayRow(day: day)
                        if day.id != days.first?.id {
                            Divider()
                        }
                    }
                }
                .padding(.horizontal, 14)
            }
            .frame(minHeight: 100, maxHeight: .infinity)
            .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private var selectedInterval: DateInterval {
        calendar.dateInterval(of: period.component, for: anchor)!
    }

    private func isCurrentPeriod(at now: Date) -> Bool {
        selectedInterval.contains(now)
    }

    private func movePeriod(by value: Int) {
        guard let date = calendar.date(byAdding: period.component, value: value, to: selectedInterval.start) else { return }
        anchor = date
    }

    private func learningDays(in interval: DateInterval, at now: Date) -> [LearningDay] {
        var date = interval.start
        var days: [LearningDay] = []
        while date < interval.end {
            days.append(LearningDay(date: date, seconds: controller.learningSeconds(on: date, at: now)))
            guard let next = calendar.date(byAdding: .day, value: 1, to: date), next > date else { break }
            date = next
        }
        return days
    }

    private func total(in interval: DateInterval, at now: Date) -> TimeInterval {
        learningDays(in: interval, at: now).reduce(0) { $0 + $1.seconds }
    }

    private func axisDates(in days: [LearningDay]) -> [Date] {
        let step = period == .week ? 1 : 5
        return days.enumerated().compactMap { index, day in
            index.isMultiple(of: step) ? day.date : nil
        }
    }

    private func periodTitle(for interval: DateInterval) -> String {
        let locale = Locale(identifier: "de_DE")
        if period == .month {
            return interval.start.formatted(.dateTime.month(.wide).year().locale(locale))
        }
        let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end)!
        let start = interval.start.formatted(.dateTime.day().month(.abbreviated).locale(locale))
        let end = lastDay.formatted(.dateTime.day().month(.abbreviated).year().locale(locale))
        return "\(start) – \(end)"
    }
}

private enum StatisticsPeriod: String, CaseIterable, Identifiable {
    case week
    case month

    var id: Self { self }
    var title: String { self == .week ? "Woche" : "Monat" }
    var component: Calendar.Component { self == .week ? .weekOfYear : .month }
}

private struct LearningDay: Identifiable {
    let date: Date
    let seconds: TimeInterval
    var id: Date { date }
}

private struct LearningSummaryTile: View {
    let title: String
    let seconds: TimeInterval
    let symbol: String
    var emphasized = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(DurationText.hoursAndMinutes(seconds))
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(emphasized ? AppTheme.accent : .primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

private struct LearningDayRow: View {
    let day: LearningDay

    var body: some View {
        HStack(spacing: 12) {
            Text(day.date, format: .dateTime.day().month(.abbreviated).year())
                .fontWeight(.medium)
            Text(day.date, format: .dateTime.weekday(.wide))
                .foregroundStyle(.secondary)
            Spacer()
            Text(DurationText.hoursAndMinutes(day.seconds))
                .monospacedDigit()
                .foregroundStyle(day.seconds > 0 ? .primary : .secondary)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

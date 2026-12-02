//
//  TimeBreakdownView.swift
//  Workout App (iOS)
//
//  Where the training time went: History's duration total, opened up into
//  time over weeks or months and the share of each activity and area.
//

import SwiftUI
import Charts

// MARK: - Data

/// One workout's time, as the breakdown counts it.
struct TimeEntry: Identifiable, Equatable {
    let id: String
    let start: Date
    let duration: TimeInterval
    /// "Strength Training", "Swimming", … — the activity type's name.
    let activity: String
    /// The trained area of the app's own sessions ("Legs", "Full body"),
    /// nil for other apps' workouts.
    let area: String?
}

/// Durations as History shows them: hours and minutes, and hours alone from
/// 100 hours up, where the minutes are noise.
enum HistoryDuration {
    static let hoursOnlyFrom: TimeInterval = 100 * 3600

    static func format(_ seconds: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.zeroFormattingBehavior = .dropAll
        if seconds >= hoursOnlyFrom {
            formatter.allowedUnits = [.hour]
            return formatter.string(from: (seconds / 3600).rounded() * 3600) ?? ""
        }
        formatter.allowedUnits = [.hour, .minute]
        // Whole minutes; under a minute still reads "0m".
        let minutes = (seconds / 60).rounded() * 60
        guard minutes > 0 else {
            formatter.zeroFormattingBehavior = .default
            formatter.allowedUnits = [.minute]
            return formatter.string(from: 0) ?? "0m"
        }
        return formatter.string(from: minutes) ?? ""
    }
}

/// The span the breakdown covers, and the bars it's drawn in.
enum TimeBreakdownPeriod: String, CaseIterable, Identifiable {
    case weeks12, months12, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weeks12:  return NSLocalizedString("12 weeks", comment: "Time breakdown: period, last 12 weeks")
        case .months12: return NSLocalizedString("12 months", comment: "Time breakdown: period, last 12 months")
        case .all:      return NSLocalizedString("All time", comment: "Time breakdown: period, everything")
        }
    }
}

/// A share of the time: an activity's or an area's.
struct TimeShare: Identifiable, Equatable {
    let name: String
    let seconds: TimeInterval
    let count: Int
    var id: String { name }
}

/// One bar: the time trained in a week, month or year.
struct TimeBucket: Identifiable, Equatable {
    let start: Date
    let seconds: TimeInterval
    var id: Date { start }
}

enum TimeBreakdown {
    /// The calendar unit of one bar.
    static func unit(for period: TimeBreakdownPeriod, entries: [TimeEntry], now: Date = .now,
                     calendar: Calendar = .current) -> Calendar.Component {
        switch period {
        case .weeks12:  return .weekOfYear
        case .months12: return .month
        case .all:
            // Monthly bars for two years of history; past that, yearly.
            guard let first = entries.map(\.start).min(),
                  let months = calendar.dateComponents([.month], from: first, to: now).month else { return .month }
            return months >= 24 ? .year : .month
        }
    }

    /// The first day the period counts, nil for all time.
    static func start(of period: TimeBreakdownPeriod, now: Date = .now, calendar: Calendar = .current) -> Date? {
        switch period {
        case .weeks12:
            let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            return calendar.date(byAdding: .weekOfYear, value: -11, to: thisWeek)
        case .months12:
            let thisMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            return calendar.date(byAdding: .month, value: -11, to: thisMonth)
        case .all:
            return nil
        }
    }

    static func entries(_ entries: [TimeEntry], in period: TimeBreakdownPeriod, now: Date = .now,
                        calendar: Calendar = .current) -> [TimeEntry] {
        guard let start = start(of: period, now: now, calendar: calendar) else { return entries }
        return entries.filter { $0.start >= start && $0.start <= now }
    }

    /// Time per name, longest first; nil names are left out.
    static func shares(_ entries: [TimeEntry], by name: (TimeEntry) -> String?) -> [TimeShare] {
        var seconds: [String: TimeInterval] = [:]
        var counts: [String: Int] = [:]
        for entry in entries {
            guard let key = name(entry) else { continue }
            seconds[key, default: 0] += entry.duration
            counts[key, default: 0] += 1
        }
        return seconds.map { TimeShare(name: $0.key, seconds: $0.value, count: counts[$0.key] ?? 0) }
            .sorted { $0.seconds != $1.seconds ? $0.seconds > $1.seconds : $0.name < $1.name }
    }

    /// Every bar from the period's start (or the first workout) to now, the
    /// empty ones too, so gaps show as gaps.
    static func buckets(_ entries: [TimeEntry], unit: Calendar.Component, from start: Date?,
                        now: Date = .now, calendar: Calendar = .current) -> [TimeBucket] {
        guard let first = start ?? entries.map(\.start).min(),
              var cursor = calendar.dateInterval(of: unit, for: first)?.start else { return [] }
        var totals: [Date: TimeInterval] = [:]
        for entry in entries {
            guard let bucket = calendar.dateInterval(of: unit, for: entry.start)?.start else { continue }
            totals[bucket, default: 0] += entry.duration
        }
        var result: [TimeBucket] = []
        while cursor <= now {
            result.append(TimeBucket(start: cursor, seconds: totals[cursor] ?? 0))
            guard let next = calendar.date(byAdding: unit, value: 1, to: cursor) else { break }
            cursor = next
        }
        return result
    }
}

// MARK: - View

/// History's duration, opened up: time over weeks or months, and how much of
/// it went to each activity and area. A row filters the chart to itself.
struct TimeBreakdownView: View {
    let entries: [TimeEntry]

    /// What the chart is narrowed to.
    private enum Filter: Equatable {
        case activity(String)
        case area(String)

        var name: String {
            switch self {
            case .activity(let name), .area(let name): return name
            }
        }

        func matches(_ entry: TimeEntry) -> Bool {
            switch self {
            case .activity(let name): return entry.activity == name
            case .area(let name):     return entry.area == name
            }
        }
    }

    @State private var period: TimeBreakdownPeriod = .months12
    @State private var filter: Filter?
    @State private var selectedDate: Date?

    private var inPeriod: [TimeEntry] { TimeBreakdown.entries(entries, in: period) }
    private var filtered: [TimeEntry] { filter.map { f in inPeriod.filter(f.matches) } ?? inPeriod }
    private var unit: Calendar.Component { TimeBreakdown.unit(for: period, entries: entries) }
    private var buckets: [TimeBucket] {
        TimeBreakdown.buckets(filtered, unit: unit,
                              from: TimeBreakdown.start(of: period) ?? entries.map(\.start).min())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                Picker(NSLocalizedString("Period", comment: "Time breakdown: period picker"), selection: $period) {
                    ForEach(TimeBreakdownPeriod.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("timeBreakdown.period")

                headline
                chartCard

                let activities = TimeBreakdown.shares(inPeriod) { $0.activity }
                if !activities.isEmpty {
                    sharesCard(title: NSLocalizedString("By activity", comment: "Time breakdown: time per activity type"),
                               shares: activities, filter: { .activity($0) })
                }
                let areas = TimeBreakdown.shares(inPeriod) { $0.area }
                if !areas.isEmpty {
                    sharesCard(title: NSLocalizedString("By area", comment: "Time breakdown: time per trained area of the app's own sessions"),
                               shares: areas, filter: { .area($0) },
                               footer: NSLocalizedString("Workouts from TrainingLab, by the area they trained.",
                                                         comment: "Time breakdown: what the area list counts"))
                }
            }
            .padding()
        }
        .pageTint()
        .navigationTitle(NSLocalizedString("Training time", comment: "Time breakdown: screen title"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: period) { selectedDate = nil }
        .onChange(of: filter) { selectedDate = nil }
    }

    // MARK: Headline

    private var headline: some View {
        let total = filtered.reduce(0) { $0 + $1.duration }
        let average = filtered.isEmpty ? 0 : total / Double(filtered.count)
        return VStack(alignment: .leading, spacing: 4) {
            Text(filter?.name ?? NSLocalizedString("All workouts", comment: "Time breakdown: no filter"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(HistoryDuration.format(total))
                .displayNumberFont(size: 40)
                .accessibilityIdentifier("timeBreakdown.total")
            Text(String(format: NSLocalizedString("%d workouts · %@ on average", comment: "Time breakdown: workout count and average length"),
                        filtered.count, HistoryDuration.format(average)))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if filter != nil {
                Button {
                    withAnimation { filter = nil }
                } label: {
                    Label(NSLocalizedString("Show all", comment: "Time breakdown: clear the filter"), systemImage: "xmark.circle.fill")
                        .font(.subheadline)
                }
                .padding(.top, 2)
                .accessibilityIdentifier("timeBreakdown.clearFilter")
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: Chart

    private var selectedBucket: TimeBucket? {
        guard let selectedDate else { return nil }
        let calendar = Calendar.current
        return buckets.first { calendar.isDate($0.start, equalTo: selectedDate, toGranularity: unit) }
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Text(NSLocalizedString("Over time", comment: "Time breakdown: chart title"))
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if let bucket = selectedBucket {
                    Text("\(bucketLabel(bucket.start)): \(HistoryDuration.format(bucket.seconds))")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .accessibilityIdentifier("timeBreakdown.selection")
                } else {
                    Text(NSLocalizedString("Tap a bar for its time", comment: "Time breakdown: chart hint"))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            Chart(buckets) { bucket in
                BarMark(x: .value("Date", bucket.start, unit: unit),
                        y: .value("Hours", bucket.seconds / 3600))
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
                    .foregroundStyle(Theme.accent.opacity(selectedBucket == nil || selectedBucket == bucket ? 1 : 0.35))
            }
            // A tap picks a bar (a second tap lets go); dragging scrubs.
            .chartXSelection(value: $selectedDate)
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .gesture(SpatialTapGesture().onEnded { tap in
                            guard let plot = proxy.plotFrame else { return }
                            let x = tap.location.x - geometry[plot].origin.x
                            guard let date: Date = proxy.value(atX: x) else { return }
                            let calendar = Calendar.current
                            if let selectedDate, calendar.isDate(selectedDate, equalTo: date, toGranularity: unit) {
                                self.selectedDate = nil
                            } else {
                                selectedDate = date
                            }
                        })
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                    AxisValueLabel(format: axisFormat)
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Theme.hairline)
                    AxisValueLabel {
                        if let hours = value.as(Double.self) {
                            Text(String(format: NSLocalizedString("%@ h", comment: "Time breakdown: chart axis, hours"),
                                        hours.formatted(.number.precision(.fractionLength(0...1)))))
                        }
                    }
                }
            }
            .frame(height: 200)
        }
        .card()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("timeBreakdown.chart")
    }

    private var axisFormat: Date.FormatStyle {
        switch unit {
        case .year:  return .dateTime.year()
        case .month: return period == .all ? .dateTime.month(.abbreviated).year(.twoDigits) : .dateTime.month(.narrow)
        default:     return .dateTime.day().month(.abbreviated)
        }
    }

    private func bucketLabel(_ date: Date) -> String {
        switch unit {
        case .year:  return date.formatted(.dateTime.year())
        case .month: return date.formatted(.dateTime.month(.wide).year())
        default:
            return String(format: NSLocalizedString("Week of %@", comment: "Time breakdown: a week, by its first day"),
                          date.formatted(.dateTime.day().month(.abbreviated)))
        }
    }

    // MARK: Shares

    private func sharesCard(title: String, shares: [TimeShare], filter make: @escaping (String) -> Filter,
                            footer: String? = nil) -> some View {
        let total = max(shares.reduce(0) { $0 + $1.seconds }, 1)
        let longest = max(shares.first?.seconds ?? 1, 1)
        return VStack(alignment: .leading, spacing: Spacing.m) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            ForEach(shares) { share in
                let rowFilter = make(share.name)
                let dimmed = filter != nil && filter != rowFilter
                Button {
                    withAnimation { filter = filter == rowFilter ? nil : rowFilter }
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(share.name)
                                .font(.subheadline.weight(filter == rowFilter ? .semibold : .regular))
                                .foregroundStyle(.primary)
                            Spacer()
                            Text(HistoryDuration.format(share.seconds))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.primary)
                            Text(String(format: NSLocalizedString("%d%%", comment: "Time breakdown: share of the total time"),
                                        Int((share.seconds / total * 100).rounded())))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 38, alignment: .trailing)
                        }
                        GeometryReader { geometry in
                            Capsule()
                                .fill(Theme.accent)
                                .frame(width: max(geometry.size.width * share.seconds / longest, 4))
                        }
                        .frame(height: 6)
                    }
                    .opacity(dimmed ? 0.4 : 1)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("\(share.name), \(HistoryDuration.format(share.seconds))"))
                .accessibilityValue(Text(String(format: NSLocalizedString("%d workouts", comment: "Time breakdown: number of workouts in a share"), share.count)))
                .accessibilityAddTraits(filter == rowFilter ? .isSelected : [])
                .accessibilityIdentifier("timeBreakdown.share")
            }
            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }
}

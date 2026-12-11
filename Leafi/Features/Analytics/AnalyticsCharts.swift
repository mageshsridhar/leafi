import Charts
import SwiftUI

/// Interactive cumulative spending pace chart (Swift Charts) with day/month scrubbing and an
/// "All" vs. "Everyday" (excluding fixed recurring bills) toggle.
struct SpendingPaceCard: View {
    let model: AnalyticsModel
    @Binding var excludeFixed: Bool
    @State private var selectedSlot: Int?

    private var activePoint: AnalyticsModel.PacePoint? {
        guard let slot = selectedSlot else { return nil }
        return model.pace.current.last(where: { $0.slot <= slot }) ?? model.pace.current.first
    }

    private func previousValue(at slot: Int) -> Decimal {
        let prev = model.pace.previous
        guard !prev.isEmpty else { return 0 }
        return prev[min(max(slot - 1, 0), prev.count - 1)].total
    }

    var body: some View {
        let pace = model.pace
        let maxPace = max(pace.current.last?.doubleValue ?? 0, pace.previous.last?.doubleValue ?? 0, 1) * 1.08
        let curTotal = activePoint?.total ?? model.spent
        let refSlot = activePoint?.slot ?? pace.elapsedSlots
        let prevTotal = activePoint != nil ? previousValue(at: refSlot) : pace.previousAtElapsed
        let diff = curTotal - prevTotal
        let hasPrev = prevTotal > 0

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(model.scope.isYTD ? "Year-to-date pace" : "Spending pace")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                if pace.fixedExcludedAmount > 0 || excludeFixed {
                    Picker("Scope", selection: $excludeFixed.animation(.snappy)) {
                        Text("All").tag(false)
                        Text("Everyday").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 146)
                    .controlSize(.mini)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .center, spacing: 8) {
                    Text(MoneyFormat.amount(curTotal < 0 ? -curTotal : curTotal))
                        .font(.title.bold())
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Spacer()
                    if hasPrev {
                        let isLower = diff <= 0
                        Text("\(isLower ? "↓" : "↑") \(MoneyFormat.amount(abs(diff), cents: false)) vs \(model.scope.previousShortLabel)")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(isLower ? Theme.positive : Theme.negative)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background((isLower ? Theme.positive : Theme.negative).opacity(0.12), in: Capsule())
                    }
                }
                subtitleText(active: activePoint, prevTotal: prevTotal, pace: pace)
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
                    .monospacedDigit()
            }

            if !pace.current.isEmpty {
                paceChart(pace: pace, active: activePoint)
                    .frame(height: 112)
                    .chartXScale(domain: 1...max(pace.totalSlots, pace.previous.count, 2))
                    .chartYScale(domain: 0...maxPace)
                    .chartXAxis(.hidden)
                    .chartYAxis(.hidden)
                    .chartXSelection(value: $selectedSlot)
                    .sensoryFeedback(.selection, trigger: selectedSlot)

                HStack(spacing: 12) {
                    legend(color: Theme.accent, dashed: false, text: model.scope.shortLabel)
                    if hasPrev {
                        legend(color: Theme.secondaryText.opacity(0.6), dashed: true, text: model.scope.previousShortLabel)
                    }
                    Spacer()
                    Text(activePoint != nil ? "Release to reset" : "Drag to scrub")
                        .font(.caption2)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
        .onChange(of: model.scope) { _, _ in selectedSlot = nil }
        .onChange(of: model.selectedCardID) { _, _ in selectedSlot = nil }
    }

    @ViewBuilder
    private func subtitleText(active: AnalyticsModel.PacePoint?, prevTotal: Decimal, pace: AnalyticsModel.PaceComparison) -> some View {
        if let active {
            let prevLabel = model.scope.isYTD
                ? "\(model.scope.previousShortLabel) \(active.label)"
                : "\(model.scope.previousShortLabel) \(active.slot)"
            if prevTotal > 0 {
                Text("\(active.label) · \(prevLabel) was \(MoneyFormat.amount(prevTotal, cents: false))")
            } else {
                Text("\(active.label) cumulative")
            }
        } else if let projected = pace.projectedTotal {
            let suffix = excludeFixed ? " · Excl. fixed bills" : ""
            Text("Through \(model.scope.shortLabel) \(pace.elapsedSlots) · On pace for \(MoneyFormat.amount(projected, cents: false))\(suffix)")
        } else if excludeFixed {
            Text("\(model.scope.label) · Excluding fixed bills")
        } else {
            Text("\(model.scope.label) total")
        }
    }

    private func paceChart(pace: AnalyticsModel.PaceComparison, active: AnalyticsModel.PacePoint?) -> some View {
        let accent = Theme.accent
        return Chart {
            ForEach(pace.previous) { p in
                LineMark(x: .value("Slot", p.slot), y: .value("Spent", p.doubleValue), series: .value("Period", "prev"))
                    .foregroundStyle(Theme.secondaryText.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3.5, 3.5]))
                    .interpolationMethod(.monotone)
            }
            ForEach(pace.current) { p in
                AreaMark(x: .value("Slot", p.slot), y: .value("Spent", p.doubleValue))
                    .foregroundStyle(LinearGradient(colors: [accent.opacity(0.26), accent.opacity(0.01)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Slot", p.slot), y: .value("Spent", p.doubleValue), series: .value("Period", "cur"))
                    .foregroundStyle(accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .interpolationMethod(.monotone)
            }
            if let active {
                RuleMark(x: .value("Selected", active.slot))
                    .foregroundStyle(accent.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
                PointMark(x: .value("Selected", active.slot), y: .value("Spent", active.doubleValue))
                    .foregroundStyle(accent)
                    .symbolSize(52)
            } else if let last = pace.current.last {
                PointMark(x: .value("Latest", last.slot), y: .value("Spent", last.doubleValue))
                    .foregroundStyle(accent)
                    .symbolSize(40)
            }
        }
    }

    private func legend(color: Color, dashed: Bool, text: String) -> some View {
        HStack(spacing: 5) {
            Capsule()
                .stroke(color, style: StrokeStyle(lineWidth: 2, dash: dashed ? [2.5, 2.5] : []))
                .frame(width: 12, height: 0.5)
            Text(text)
        }
        .font(.caption2)
        .foregroundStyle(Theme.secondaryText)
    }
}

/// Interactive category donut (Swift Charts `SectorMark`) with slice/row selection and an inline
/// transaction preview + drill-down link.
struct CategoryDonutCard: View {
    let model: AnalyticsModel
    let accessibleColors: Bool
    @Binding var selectedCategory: CategoryID?
    let onDrillDown: (CategoryID) -> Void

    @State private var selectedAngle: Double?

    private var totalAmount: Decimal {
        model.breakdown.reduce(Decimal(0)) { $0 + $1.amount }
    }

    private var sliceRanges: [(slice: Spending.Slice, range: Range<Double>)] {
        var result: [(Spending.Slice, Range<Double>)] = []
        var cursor: Double = 0
        for slice in model.breakdown {
            let v = max(0, NSDecimalNumber(decimal: slice.amount).doubleValue)
            result.append((slice, cursor..<(cursor + v)))
            cursor += v
        }
        return result
    }

    var body: some View {
        let totalDouble = max(NSDecimalNumber(decimal: totalAmount).doubleValue, 0.0001)
        let activeSlice = selectedCategory.flatMap { cat in model.breakdown.first { $0.category == cat } }

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Categories")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                Text(activeSlice != nil ? "Tap to clear" : "Tap slice or row")
                    .font(.caption2)
                    .foregroundStyle(Theme.secondaryText)
            }

            if model.breakdown.isEmpty {
                Text("No spending in \(model.scope.label).")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.vertical, 12)
            } else {
                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        Chart(model.breakdown, id: \.category) { slice in
                            let val = max(0, NSDecimalNumber(decimal: slice.amount).doubleValue)
                            let isSelected = selectedCategory == slice.category
                            let isDimmed = selectedCategory != nil && !isSelected
                            SectorMark(
                                angle: .value("Amount", val),
                                innerRadius: .ratio(0.62),
                                outerRadius: isSelected ? .ratio(1.0) : .ratio(0.92),
                                angularInset: 2
                            )
                            .cornerRadius(4)
                            .foregroundStyle(Theme.chartColor(for: slice.category, accessible: accessibleColors))
                            .opacity(isDimmed ? 0.28 : 1.0)
                        }
                        .chartAngleSelection(value: $selectedAngle)
                        .frame(width: 116, height: 116)
                        .onChange(of: selectedAngle) { _, angle in
                            guard let angle else { return }
                            if let match = sliceRanges.first(where: { $0.range.contains(angle) })?.slice.category {
                                withAnimation(.snappy(duration: 0.22)) {
                                    selectedCategory = (selectedCategory == match) ? nil : match
                                }
                            }
                            selectedAngle = nil
                        }

                        VStack(spacing: 1) {
                            if let activeSlice {
                                let pct = Int((NSDecimalNumber(decimal: activeSlice.amount).doubleValue / totalDouble * 100).rounded())
                                Text("\(pct)%")
                                    .font(.headline.bold())
                                    .monospacedDigit()
                                Text(activeSlice.category.displayName)
                                    .font(.caption2)
                                    .foregroundStyle(Theme.secondaryText)
                                    .lineLimit(1)
                                    .frame(maxWidth: 66)
                            } else {
                                Text(MoneyFormat.amount(totalAmount, cents: false))
                                    .font(.subheadline.bold())
                                    .monospacedDigit()
                                    .minimumScaleFactor(0.75)
                                    .lineLimit(1)
                                Text(model.scope.shortLabel)
                                    .font(.caption2)
                                    .foregroundStyle(Theme.secondaryText)
                            }
                        }
                        .allowsHitTesting(false)
                    }

                    VStack(spacing: 3) {
                        ForEach(model.breakdown.prefix(5), id: \.category) { slice in
                            let isSelected = selectedCategory == slice.category
                            let isDimmed = selectedCategory != nil && !isSelected
                            let pct = Int((NSDecimalNumber(decimal: slice.amount).doubleValue / totalDouble * 100).rounded())
                            Button {
                                withAnimation(.snappy(duration: 0.22)) {
                                    selectedCategory = isSelected ? nil : slice.category
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    RoundedRectangle(cornerRadius: 2.5)
                                        .fill(Theme.chartColor(for: slice.category, accessible: accessibleColors))
                                        .frame(width: 8, height: 8)
                                    Text(slice.category.displayName)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    Text(MoneyFormat.amount(slice.amount, cents: false))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .monospacedDigit()
                                    Text("\(pct)%")
                                        .font(.caption2)
                                        .foregroundStyle(Theme.secondaryText)
                                        .monospacedDigit()
                                        .frame(width: 28, alignment: .trailing)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .background(isSelected ? Theme.accent.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
                                .opacity(isDimmed ? 0.42 : 1.0)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .sensoryFeedback(.selection, trigger: selectedCategory)

                if let activeSlice {
                    let preview = model.transactions(for: activeSlice.category)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("\(activeSlice.category.displayName) · \(MoneyFormat.amount(activeSlice.amount))")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.secondaryText)
                            Spacer()
                            Button {
                                onDrillDown(activeSlice.category)
                            } label: {
                                HStack(spacing: 3) {
                                    Text("View all (\(preview.count))")
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.semibold))
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                            }
                            .buttonStyle(.plain)
                        }
                        ForEach(preview.prefix(3)) { tx in
                            NavigationLink(value: tx) {
                                HStack(spacing: 6) {
                                    Text(tx.merchantName)
                                        .font(.caption)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("\(tx.effectiveDate.monthKey.shortName) \(tx.effectiveDate.day)")
                                        .font(.caption2)
                                        .foregroundStyle(Theme.secondaryText)
                                    Spacer()
                                    Text(MoneyFormat.amount(tx.amount))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .monospacedDigit()
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(Theme.secondaryText.opacity(0.6))
                                }
                                .padding(.vertical, 2)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(10)
                    .background(Theme.background.opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
    }
}

/// Compact dollar formatter for direct bar value annotations (e.g. "$0", "$52", "$340", "$1.3k", "$2k").
private func compactChartAmount(_ amount: Decimal) -> String {
    let v = max(0, NSDecimalNumber(decimal: amount).doubleValue)
    if v == 0 { return "$0" }
    if v < 1 { return "$1" }
    if v < 999.5 { return "$\(Int(v.rounded()))" }
    if v < 9_950 {
        let tenths = Int((v / 100.0).rounded())
        return tenths % 10 == 0 ? "$\(tenths / 10)k" : "$\(tenths / 10).\(tenths % 10)k"
    }
    return "$\(Int((v / 1_000.0).rounded()))k"
}

/// Full-width daily bar chart (Mon–Sun) with direct dollar labels above each bar,
/// dashed daily average rule, and optional tap-to-inspect purchase count.
struct WeeklySpendCard: View {
    let week: AnalyticsModel.Week
    @State private var selectedDay: Int?

    private static let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    var body: some View {
        let avgDouble = max(0, NSDecimalNumber(decimal: week.average).doubleValue)
        let peakDouble = week.days.map { max(0, NSDecimalNumber(decimal: $0).doubleValue) }.max() ?? 0
        let yMax = max(peakDouble, avgDouble, 1) * 1.28
        let clampedSelected = selectedDay.map { min(max($0, 0), 6) }

        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("This week")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                if let idx = clampedSelected {
                    let c = week.counts[idx]
                    Text("\(Self.dayNames[idx]) · \(c) \(c == 1 ? "purchase" : "purchases")")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                } else {
                    Text("\(MoneyFormat.amount(week.average, cents: false))/day avg")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }

            if let idx = clampedSelected {
                Text(MoneyFormat.amount(week.days[idx], cents: week.days[idx] > 0 && week.days[idx] < 100))
                    .font(.title3.bold())
                    .monospacedDigit()
                    .lineLimit(1)
            } else {
                Text(MoneyFormat.amount(week.total, cents: false))
                    .font(.title3.bold())
                    .monospacedDigit()
                    .lineLimit(1)
            }

            VStack(spacing: 6) {
                Chart {
                    if avgDouble > 0 {
                        RuleMark(y: .value("Avg", avgDouble))
                            .foregroundStyle(Theme.secondaryText.opacity(0.35))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                    ForEach(0..<7, id: \.self) { i in
                        let val = max(0, NSDecimalNumber(decimal: week.days[i]).doubleValue)
                        let isFuture = i > week.todayIndex
                        let active = clampedSelected == i || (clampedSelected == nil && i == week.todayIndex)
                        BarMark(
                            x: .value("Day", "\(i)"),
                            y: .value("Spent", val),
                            width: .ratio(0.52)
                        )
                        .foregroundStyle(active ? Theme.accent : (isFuture ? Theme.track : Theme.secondaryText.opacity(0.32)))
                        .cornerRadius(4.5)
                        .annotation(position: .top, spacing: 4) {
                            if !isFuture {
                                Text(compactChartAmount(week.days[i]))
                                    .font(.system(size: 10.5, weight: active ? .bold : .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(active ? Theme.accent : (val > 0 ? Color.primary.opacity(0.85) : Theme.secondaryText.opacity(0.55)))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                        }
                    }
                }
                .chartXScale(domain: ["0", "1", "2", "3", "4", "5", "6"])
                .chartYScale(domain: 0...yMax)
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartPlotStyle { $0.padding(0) }
                .allowsHitTesting(false)
                .frame(height: 108)

                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        let active = clampedSelected == i || (clampedSelected == nil && i == week.todayIndex)
                        Text(Self.dayNames[i])
                            .font(.caption2.weight(active ? .bold : .medium))
                            .foregroundStyle(active ? Theme.accent : Theme.secondaryText)
                            .frame(maxWidth: .infinity)
                    }
                }
                .allowsHitTesting(false)
            }
            .overlay {
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        Button {
                            selectedDay = (selectedDay == i) ? nil : i
                        } label: {
                            Color.clear.contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(Self.dayNames[i]), \(MoneyFormat.amount(week.days[i]))")
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: clampedSelected)
            .onChange(of: week) { _, _ in selectedDay = nil }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
    }
}

/// Full-width 6-month trend bar chart with direct dollar labels above every month and dashed
/// 6-month average rule. Tapping any month jumps the whole Analytics dashboard to that month.
struct SixMonthTrendCard: View {
    let points: [AnalyticsModel.MonthPoint]
    let average: Decimal
    let activeScope: AnalyticsScope
    let onSelectMonth: (MonthKey) -> Void

    var body: some View {
        let avgDouble = max(0, NSDecimalNumber(decimal: average).doubleValue)
        let peakDouble = points.map { max(0, $0.doubleValue) }.max() ?? 0
        let yMax = max(peakDouble, avgDouble, 1) * 1.28
        let selectedMonth: MonthKey? = if case .month(let m) = activeScope { m } else { nil }
        let selectedPoint = selectedMonth.flatMap { m in points.first { $0.month == m } }
        let showingPastMonth = selectedPoint != nil && selectedPoint?.month != points.last?.month

        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("6 months")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                if showingPastMonth, let pt = selectedPoint {
                    let diff = pt.amount - average
                    Text("\(pt.month.shortName) · \(diff >= 0 ? "+" : "-")\(MoneyFormat.amount(abs(diff), cents: false)) vs avg")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .monospacedDigit()
                        .lineLimit(1)
                } else {
                    Text("6-mo avg · Tap month")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
            }

            if showingPastMonth, let pt = selectedPoint {
                Text(MoneyFormat.amount(pt.amount, cents: false))
                    .font(.title3.bold())
                    .monospacedDigit()
                    .lineLimit(1)
            } else {
                Text(MoneyFormat.amount(average, cents: false))
                    .font(.title3.bold())
                    .monospacedDigit()
                    .lineLimit(1)
            }

            VStack(spacing: 6) {
                Chart {
                    if avgDouble > 0 {
                        RuleMark(y: .value("Avg", avgDouble))
                            .foregroundStyle(Theme.secondaryText.opacity(0.4))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                    ForEach(0..<points.count, id: \.self) { idx in
                        let pt = points[idx]
                        let val = max(0, pt.doubleValue)
                        let isSelectedMonth = selectedMonth == pt.month
                        BarMark(
                            x: .value("Month", "\(idx)"),
                            y: .value("Spent", val),
                            width: .ratio(0.48)
                        )
                        .foregroundStyle(isSelectedMonth ? Color.primary : Theme.secondaryText.opacity(0.32))
                        .cornerRadius(4.5)
                        .annotation(position: .top, spacing: 4) {
                            Text(compactChartAmount(pt.amount))
                                .font(.system(size: 10.5, weight: isSelectedMonth ? .bold : .medium))
                                .monospacedDigit()
                                .foregroundStyle(isSelectedMonth ? Color.primary : (val > 0 ? Color.primary.opacity(0.85) : Theme.secondaryText.opacity(0.55)))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }
                .chartXScale(domain: points.indices.map { "\($0)" })
                .chartYScale(domain: 0...yMax)
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartPlotStyle { $0.padding(0) }
                .allowsHitTesting(false)
                .frame(height: 108)

                HStack(spacing: 0) {
                    ForEach(0..<points.count, id: \.self) { idx in
                        let pt = points[idx]
                        let isSelectedMonth = selectedMonth == pt.month
                        Text(pt.month.shortName)
                            .font(.caption2.weight(isSelectedMonth ? .bold : .medium))
                            .foregroundStyle(isSelectedMonth ? Color.primary : Theme.secondaryText)
                            .frame(maxWidth: .infinity)
                    }
                }
                .allowsHitTesting(false)
            }
            .overlay {
                HStack(spacing: 0) {
                    ForEach(0..<points.count, id: \.self) { idx in
                        let pt = points[idx]
                        Button {
                            onSelectMonth(pt.month)
                        } label: {
                            Color.clear.contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(pt.month.name), \(MoneyFormat.amount(pt.amount, cents: false))")
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: selectedMonth)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
    }
}

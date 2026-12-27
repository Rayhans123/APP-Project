import AppIntents
import SwiftUI
import WidgetKit

private let appGroup = "group.com.example.keuangan"
private let bgColor = Color(red: 0.11, green: 0.16, blue: 0.24)
private let cardColor = Color(red: 0.13, green: 0.20, blue: 0.30)
private let incomeColor = Color(red: 0.21, green: 0.79, blue: 0.58)
private let expenseColor = Color(red: 1.0, green: 0.60, blue: 0.50)
private let secondaryText = Color(red: 0.67, green: 0.72, blue: 0.80)
private let mutedText = Color(red: 0.40, green: 0.45, blue: 0.55)

struct BalanceEntry: TimelineEntry {
  let date: Date
  let balance: String
  let hidden: Bool
  let summary: String
  let todayIncome: String
  let todayExpense: String
  let monthIncome: String
  let monthExpense: String
  let chartIncome: [Int]
  let chartExpense: [Int]

  var displayBalance: String { hidden ? "••••••" : balance }
}

private func parseIntList(_ raw: String) -> [Int] {
  raw.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
}

struct BalanceProvider: TimelineProvider {
  func placeholder(in context: Context) -> BalanceEntry {
    BalanceEntry(
      date: Date(),
      balance: "Rp 0",
      hidden: false,
      summary: "Finora",
      todayIncome: "Rp 0",
      todayExpense: "Rp 0",
      monthIncome: "Rp 0",
      monthExpense: "Rp 0",
      chartIncome: [],
      chartExpense: []
    )
  }

  func getSnapshot(in context: Context, completion: @escaping (BalanceEntry) -> Void) {
    completion(readEntry())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<BalanceEntry>) -> Void) {
    let entry = readEntry()
    let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
    completion(Timeline(entries: [entry], policy: .after(next)))
  }

  private func readEntry() -> BalanceEntry {
    let group = UserDefaults(suiteName: appGroup)
    let value =
      group?.string(forKey: "widget_balance_value")
      ?? group?.string(forKey: "widget_balance_label")
      ?? "Rp 0"
    let hidden = group?.bool(forKey: "widget_balance_hidden") ?? false
    let summary = group?.string(forKey: "widget_summary") ?? "Belum ada data"
    return BalanceEntry(
      date: Date(),
      balance: value,
      hidden: hidden,
      summary: summary,
      todayIncome: group?.string(forKey: "widget_today_income") ?? "Rp 0",
      todayExpense: group?.string(forKey: "widget_today_expense") ?? "Rp 0",
      monthIncome: group?.string(forKey: "widget_month_income") ?? "Rp 0",
      monthExpense: group?.string(forKey: "widget_month_expense") ?? "Rp 0",
      chartIncome: parseIntList(group?.string(forKey: "widget_chart_income") ?? ""),
      chartExpense: parseIntList(group?.string(forKey: "widget_chart_expense") ?? "")
    )
  }
}

@available(iOS 17.0, *)
struct ToggleBalanceIntent: AppIntent {
  static var title: LocalizedStringResource = "Tampilkan atau sembunyikan saldo"

  func perform() async throws -> some IntentResult {
    let defaults = UserDefaults(suiteName: appGroup)
    let hidden = defaults?.bool(forKey: "widget_balance_hidden") ?? false
    defaults?.set(!hidden, forKey: "widget_balance_hidden")
    defaults?.synchronize()
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}

private struct ToggleBalanceButton: View {
  let hidden: Bool

  var body: some View {
    if #available(iOS 17.0, *) {
      Button(intent: ToggleBalanceIntent()) {
        Image(systemName: hidden ? "eye" : "eye.slash")
          .font(.system(size: 13, weight: .semibold))
          .foregroundColor(secondaryText)
          .frame(width: 26, height: 26)
          .background(cardColor)
          .clipShape(Circle())
      }
      .buttonStyle(.plain)
    } else {
      Image(systemName: hidden ? "eye" : "eye.slash")
        .font(.system(size: 13, weight: .semibold))
        .foregroundColor(secondaryText)
        .frame(width: 26, height: 26)
        .background(cardColor)
        .clipShape(Circle())
    }
  }
}

private struct StatBox: View {
  let title: String
  let income: String
  let expense: String

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(title)
        .font(.system(size: 9))
        .foregroundColor(secondaryText)
      Text("Masuk \(income)")
        .font(.system(size: 9, weight: .medium))
        .foregroundColor(incomeColor)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
      Text("Keluar \(expense)")
        .font(.system(size: 9, weight: .medium))
        .foregroundColor(expenseColor)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(6)
    .background(cardColor)
    .cornerRadius(10)
  }
}

private struct QuickAddButton: View {
  let title: String
  let kind: String
  let color: Color

  var body: some View {
    Link(destination: URL(string: "finora://quick-add?kind=\(kind)")!) {
      Text(title)
        .font(.system(size: 11, weight: .semibold))
        .foregroundColor(color)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(cardColor)
        .cornerRadius(10)
    }
  }
}

private struct MiniChartView: View {
  let income: [Int]
  let expense: [Int]

  var body: some View {
    let count = max(income.count, expense.count)
    let maxValue = max(income.max() ?? 0, expense.max() ?? 0, 1)
    GeometryReader { geometry in
      HStack(alignment: .bottom, spacing: 4) {
        ForEach(0..<count, id: \.self) { index in
          let inc = index < income.count ? income[index] : 0
          let exp = index < expense.count ? expense[index] : 0
          HStack(alignment: .bottom, spacing: 1) {
            RoundedRectangle(cornerRadius: 2)
              .fill(incomeColor)
              .frame(height: max(2, CGFloat(inc) / CGFloat(maxValue) * geometry.size.height))
            RoundedRectangle(cornerRadius: 2)
              .fill(expenseColor)
              .frame(height: max(2, CGFloat(exp) / CGFloat(maxValue) * geometry.size.height))
          }
          .frame(maxWidth: .infinity, alignment: .bottom)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
  }
}

private struct CardBackground: ViewModifier {
  func body(content: Content) -> some View {
    if #available(iOS 17.0, *) {
      content.containerBackground(for: .widget) { bgColor }
    } else {
      content.background(bgColor)
    }
  }
}

struct FinoraSummaryView: View {
  var entry: BalanceEntry
  @Environment(\.widgetFamily) private var family

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .center) {
        Text("Total Saldo · Finora")
          .font(.system(size: 10, weight: .semibold))
          .foregroundColor(secondaryText)
        Spacer()
        ToggleBalanceButton(hidden: entry.hidden)
      }
      Text(entry.displayBalance)
        .font(.system(size: family == .systemSmall ? 20 : 22, weight: .bold))
        .foregroundColor(Color(red: 0.96, green: 0.97, blue: 0.98))
        .minimumScaleFactor(0.5)
        .lineLimit(1)
      if family == .systemMedium {
        HStack(spacing: 6) {
          StatBox(title: "Hari ini", income: entry.todayIncome, expense: entry.todayExpense)
          StatBox(title: "Bulan ini", income: entry.monthIncome, expense: entry.monthExpense)
        }
        HStack(spacing: 6) {
          QuickAddButton(title: "+ Keluar", kind: "expense", color: expenseColor)
          QuickAddButton(title: "+ Masuk", kind: "income", color: incomeColor)
        }
      } else {
        Text(entry.summary)
          .font(.system(size: 10))
          .foregroundColor(mutedText)
          .lineLimit(1)
        Spacer(minLength: 0)
        QuickAddButton(title: "+ Catat Cepat", kind: "expense", color: incomeColor)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .padding(12)
    .modifier(CardBackground())
  }
}

struct FinoraChartView: View {
  var entry: BalanceEntry

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .center) {
        VStack(alignment: .leading, spacing: 0) {
          Text("Grafik Arus Kas · Finora")
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(secondaryText)
          Text(entry.displayBalance)
            .font(.system(size: 20, weight: .bold))
            .foregroundColor(Color(red: 0.96, green: 0.97, blue: 0.98))
            .minimumScaleFactor(0.5)
            .lineLimit(1)
        }
        Spacer()
        ToggleBalanceButton(hidden: entry.hidden)
      }
      MiniChartView(income: entry.chartIncome, expense: entry.chartExpense)
        .frame(height: 50)
      HStack(spacing: 6) {
        StatBox(title: "Hari ini", income: entry.todayIncome, expense: entry.todayExpense)
        StatBox(title: "Bulan ini", income: entry.monthIncome, expense: entry.monthExpense)
      }
      HStack(spacing: 6) {
        QuickAddButton(title: "+ Keluar", kind: "expense", color: expenseColor)
        QuickAddButton(title: "+ Masuk", kind: "income", color: incomeColor)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .padding(12)
    .modifier(CardBackground())
  }
}

struct FinoraWidget: Widget {
  let kind = "FinoraWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: BalanceProvider()) { entry in
      FinoraSummaryView(entry: entry)
    }
    .configurationDisplayName("Finora · Ringkasan")
    .description("Saldo, pemasukan & pengeluaran hari ini dan bulan ini, plus tombol catat cepat.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

struct FinoraChartWidget: Widget {
  let kind = "FinoraChartWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: BalanceProvider()) { entry in
      FinoraChartView(entry: entry)
    }
    .configurationDisplayName("Finora · Grafik")
    .description("Saldo dengan grafik arus kas 7 hari terakhir dan tombol catat cepat.")
    .supportedFamilies([.systemMedium, .systemLarge])
  }
}

@main
struct FinoraWidgetBundle: WidgetBundle {
  var body: some Widget {
    FinoraWidget()
    FinoraChartWidget()
  }
}

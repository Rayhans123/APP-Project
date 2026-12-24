import SwiftUI
import WidgetKit

private let appGroup = "group.com.example.keuangan"

struct BalanceEntry: TimelineEntry {
  let date: Date
  let balance: String
  let summary: String
}

struct BalanceProvider: TimelineProvider {
  func placeholder(in context: Context) -> BalanceEntry {
    BalanceEntry(date: Date(), balance: "Rp 0", summary: "Finora")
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
    let balance = group?.string(forKey: "widget_balance_label") ?? "Rp 0"
    let summary = group?.string(forKey: "widget_summary") ?? "Belum ada data"
    return BalanceEntry(date: Date(), balance: balance, summary: summary)
  }
}

struct FinoraWidgetEntryView: View {
  var entry: BalanceEntry

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("Total Saldo")
        .font(.caption)
        .foregroundColor(Color(red: 0.67, green: 0.72, blue: 0.80))
      Text(entry.balance)
        .font(.headline)
        .bold()
        .foregroundColor(Color(red: 0.96, green: 0.97, blue: 0.98))
        .minimumScaleFactor(0.5)
        .lineLimit(1)
      Text(entry.summary)
        .font(.caption2)
        .foregroundColor(Color(red: 0.40, green: 0.45, blue: 0.55))
        .lineLimit(1)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .padding()
    .background(Color(red: 0.11, green: 0.16, blue: 0.24))
  }
}

@main
struct FinoraWidget: Widget {
  let kind = "FinoraWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: BalanceProvider()) { entry in
      if #available(iOS 17.0, *) {
        FinoraWidgetEntryView(entry: entry)
          .containerBackground(for: .widget) {
            Color(red: 0.11, green: 0.16, blue: 0.24)
          }
      } else {
        FinoraWidgetEntryView(entry: entry)
      }
    }
    .configurationDisplayName("Finora")
    .description("Ringkasan total saldo Finora.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

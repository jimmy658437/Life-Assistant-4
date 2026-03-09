//
//  ContentView.swift
//  Life Assistant 4
//
//  Created by 114-2Workshop12 on 2026/3/9.
//

import SwiftUI
import Combine

// MARK: - Simple Models
struct TransactionItem: Identifiable, Hashable {
    enum Kind: String, CaseIterable, Identifiable { case expense, income; var id: String { rawValue } }
    let id = UUID()
    var date: Date
    var title: String
    var amount: Double
    var kind: Kind
}

struct CalendarEvent: Identifiable, Hashable {
    let id = UUID()
    var date: Date // stores date and time
    var title: String
    var note: String = ""
}

@MainActor
final class AppModel: ObservableObject {
    // Shared transactions
    @Published var transactions: [TransactionItem] = [
        .init(date: .now, title: "午餐", amount: 150, kind: .expense),
        .init(date: .now, title: "薪水", amount: 32000, kind: .income)
    ]

    // Shared events
    @Published var events: [CalendarEvent] = [
        .init(date: Date(), title: "和朋友吃飯", note: "帶相機"),
        .init(date: Calendar.current.date(byAdding: .day, value: 2, to: Date())!, title: "專案會議", note: "準備簡報")
    ]
}

struct ContentView: View {
    @StateObject private var model = AppModel()

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("首頁", systemImage: "house") }
            BudgetView()
                .tabItem { Label("記帳", systemImage: "creditcard") }
            CalendarView()
                .tabItem { Label("行事曆", systemImage: "calendar") }
        }
        .environmentObject(model)
    }
}

// MARK: - 首頁整合
struct HomeView: View {
    @EnvironmentObject private var model: AppModel

    private var currencyCode: String { Locale.current.currency?.identifier ?? "TWD" }
    private var totalIncome: Double { model.transactions.filter { $0.kind == .income }.map { $0.amount }.reduce(0, +) }
    private var totalExpense: Double { model.transactions.filter { $0.kind == .expense }.map { $0.amount }.reduce(0, +) }
    private var balance: Double { totalIncome - totalExpense }
    private var todayEvents: [CalendarEvent] { model.events.filter { Calendar.current.isDateInToday($0.date) } }

    var body: some View {
        NavigationStack {
            List {
                Section("本月收支摘要") {
                    HStack { Text("收入"); Spacer(); Text(totalIncome, format: .currency(code: currencyCode)).foregroundStyle(.green) }
                    HStack { Text("支出"); Spacer(); Text(totalExpense, format: .currency(code: currencyCode)).foregroundStyle(.red) }
                    Divider()
                    HStack { Text("結餘"); Spacer(); Text(balance, format: .currency(code: currencyCode)).fontWeight(.semibold).foregroundStyle(balance >= 0 ? .green : .red) }
                }

                Section("今日行程") {
                    if todayEvents.isEmpty {
                        Text("今天沒有行程").foregroundStyle(.secondary)
                    } else {
                        ForEach(todayEvents) { e in
                            NavigationLink {
                                // Find binding into shared model
                                if let idx = model.events.firstIndex(where: { $0.id == e.id }) {
                                    EventDetailView(event: Binding(get: { model.events[idx] }, set: { model.events[idx] = $0 })) { deleted in
                                        model.events.removeAll { $0.id == deleted.id }
                                    }
                                } else {
                                    Text("找不到行程")
                                }
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(e.title)
                                    Text(e.date, style: .time).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("首頁")
        }
    }
}

// MARK: - 記帳分頁
struct BudgetView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            List {
                Section("本月總覽") {
                    HStack {
                        Text("收入")
                        Spacer()
                        Text(totalIncome, format: .currency(code: currencyCode))
                            .foregroundStyle(.green)
                    }
                    HStack {
                        Text("支出")
                        Spacer()
                        Text(totalExpense, format: .currency(code: currencyCode))
                            .foregroundStyle(.red)
                    }
                    Divider()
                    HStack {
                        Text("結餘")
                        Spacer()
                        Text(balance, format: .currency(code: currencyCode))
                            .fontWeight(.semibold)
                            .foregroundStyle(balance >= 0 ? .green : .red)
                    }
                }

                Section("明細") {
                    ForEach(model.transactions.sorted(by: { $0.date > $1.date })) { item in
                        if let binding = binding(for: item) {
                            NavigationLink {
                                TransactionDetailView(item: binding) { deleted in
                                    model.transactions.removeAll { $0.id == deleted.id }
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(item.title).font(.headline)
                                        Text(item.date, style: .date).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(item.amount, format: .currency(code: currencyCode))
                                        .foregroundStyle(item.kind == .income ? .green : .red)
                                }
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("\(item.title), \(item.date.formatted(date: .abbreviated, time: .omitted)), \(item.kind == .income ? "收入" : "支出") \(Int(item.amount))")
                        }
                    }
                    .onDelete(perform: delete)
                }
            }
            .navigationTitle("記帳")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Label("新增", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddTransactionView { newItem in
                    model.transactions.append(newItem)
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    private var currencyCode: String { Locale.current.currency?.identifier ?? "TWD" }
    private var totalIncome: Double { model.transactions.filter { $0.kind == .income }.map { $0.amount }.reduce(0, +) }
    private var totalExpense: Double { model.transactions.filter { $0.kind == .expense }.map { $0.amount }.reduce(0, +) }
    private var balance: Double { totalIncome - totalExpense }

    private func delete(at offsets: IndexSet) {
        let sorted = model.transactions.sorted(by: { $0.date > $1.date })
        for index in offsets {
            let id = sorted[index].id
            model.transactions.removeAll { $0.id == id }
        }
    }

    private func binding(for item: TransactionItem) -> Binding<TransactionItem>? {
        guard let index = model.transactions.firstIndex(where: { $0.id == item.id }) else { return nil }
        return Binding(get: { model.transactions[index] }, set: { model.transactions[index] = $0 })
    }
}

struct AddTransactionView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var amountText = ""
    @State private var date = Date()
    @State private var kind: TransactionItem.Kind = .expense

    var onAdd: (TransactionItem) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("基本資訊") {
                    TextField("項目名稱", text: $title)
                    TextField("金額", text: $amountText)
                        .keyboardType(.decimalPad)
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                    Picker("類型", selection: $kind) {
                        ForEach(TransactionItem.Kind.allCases) { k in
                            Text(k == .income ? "收入" : "支出").tag(k)
                        }
                    }
                }
            }
            .navigationTitle("新增紀錄")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加入") { add() }
                        .disabled(!canSubmit)
                }
            }
        }
    }

    private var canSubmit: Bool {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        return Double(amountText) != nil
    }

    private func add() {
        guard let amount = Double(amountText) else { return }
        let item = TransactionItem(date: date, title: title, amount: amount, kind: kind)
        onAdd(item)
        dismiss()
    }
}

struct TransactionDetailView: View {
    @Binding var item: TransactionItem
    var onDelete: (TransactionItem) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var amountText: String = ""

    var body: some View {
        Form {
            Section("詳細資訊") {
                TextField("項目名稱", text: $item.title)
                TextField("金額", text: $amountText)
                    .keyboardType(.decimalPad)
                    .onAppear { amountText = String(item.amount) }
                    .onChange(of: amountText) { newValue in
                        if let v = Double(newValue) { item.amount = v }
                    }
                DatePicker("日期", selection: $item.date, displayedComponents: .date)
                Picker("類型", selection: $item.kind) {
                    ForEach(TransactionItem.Kind.allCases) { k in
                        Text(k == .income ? "收入" : "支出").tag(k)
                    }
                }
            }
            Section {
                Button(role: .destructive) {
                    onDelete(item)
                    dismiss()
                } label: { Text("刪除紀錄") }
            }
        }
        .navigationTitle("明細")
    }
}

// MARK: - 行事曆分頁
struct CalendarView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selectedDate = Calendar.current.startOfDay(for: .now)
    @State private var showingCreate = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                MonthGrid(selected: $selectedDate)
                Divider()
                List {
                    Section(header: Text(selectedDate, format: .dateTime.year().month().day())) {
                        ForEach(eventsForSelected) { event in
                            if let binding = binding(for: event) {
                                NavigationLink {
                                    EventDetailView(event: binding) { deleted in
                                        model.events.removeAll { $0.id == deleted.id }
                                    }
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(event.title)
                                        Text(event.date, style: .time).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle("行事曆")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingCreate = true } label: { Label("新增", systemImage: "plus") }
                }
            }
            .sheet(isPresented: $showingCreate) {
                CreateEventView(defaultDate: selectedDate) { newEvent in
                    model.events.append(newEvent)
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    private var eventsForSelected: [CalendarEvent] {
        model.events.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
    }

    private func delete(at offsets: IndexSet) {
        let filtered = eventsForSelected
        for index in offsets {
            let id = filtered[index].id
            model.events.removeAll { $0.id == id }
        }
    }

    private func binding(for event: CalendarEvent) -> Binding<CalendarEvent>? {
        guard let index = model.events.firstIndex(where: { $0.id == event.id }) else { return nil }
        return Binding(get: { model.events[index] }, set: { model.events[index] = $0 })
    }
}

struct EventDetailView: View {
    @Binding var event: CalendarEvent
    var onDelete: (CalendarEvent) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("詳細資訊") {
                TextField("事件名稱", text: $event.title)
                DatePicker("日期與時間", selection: $event.date)
                TextField("備忘錄", text: $event.note, axis: .vertical)
                    .lineLimit(3...6)
            }
            Section {
                Button(role: .destructive) {
                    onDelete(event)
                    dismiss()
                } label: { Text("刪除事件") }
            }
        }
        .navigationTitle("事件")
    }
}

struct CreateEventView: View {
    var defaultDate: Date
    var onCreate: (CalendarEvent) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var date: Date
    @State private var note: String = ""

    init(defaultDate: Date, onCreate: @escaping (CalendarEvent) -> Void) {
        self.defaultDate = defaultDate
        self.onCreate = onCreate
        _date = State(initialValue: defaultDate)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("建立行程") {
                    TextField("標題", text: $title)
                    DatePicker("日期與時間", selection: $date)
                    TextField("備忘錄", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("新行程")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("建立") { create() }
                        .disabled(!canCreate)
                }
            }
        }
    }

    private var canCreate: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func create() {
        let event = CalendarEvent(date: date, title: title, note: note)
        onCreate(event)
        dismiss()
    }
}

struct MonthGrid: View {
    @Binding var selected: Date
    @State private var currentMonthAnchor = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date()))!

    private var daysInMonth: [Date] {
        let cal = Calendar.current
        guard let range = cal.range(of: .day, in: .month, for: currentMonthAnchor) else { return [] }
        let startOfMonth = currentMonthAnchor
        let firstWeekday = cal.component(.weekday, from: startOfMonth)
        let leadingBlanks = (firstWeekday + 6) % 7 // make Monday=1 -> 0 leading if Monday, adjust if Sunday-start
        let dates: [Date] = range.compactMap { day -> Date? in
            cal.date(byAdding: DateComponents(day: day - 1), to: startOfMonth)
        }
        let blanks = Array(repeating: Date.distantPast, count: leadingBlanks)
        return blanks + dates
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(currentMonthAnchor, format: .dateTime.year().month())
                    .font(.headline)
                Spacer()
                Button { shiftMonth(1) } label: { Image(systemName: "chevron.right") }
            }

            let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(["一","二","三","四","五","六","日"], id: \.self) { w in
                    Text(w).font(.caption).foregroundStyle(.secondary)
                }
                ForEach(daysInMonth, id: \.self) { date in
                    if date == Date.distantPast {
                        Color.clear.frame(height: 36)
                    } else {
                        DayCell(date: date, selected: $selected)
                    }
                }
            }
        }
        .padding(.horizontal)
    }

    private func shiftMonth(_ delta: Int) {
        if let newMonth = Calendar.current.date(byAdding: .month, value: delta, to: currentMonthAnchor) {
            currentMonthAnchor = newMonth
            // keep selected within new month if possible
            let comps = Calendar.current.dateComponents([.year, .month, .day], from: selected)
            if let day = comps.day,
               let start = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: newMonth)),
               let range = Calendar.current.range(of: .day, in: .month, for: newMonth),
               day <= range.count,
               let newSelected = Calendar.current.date(byAdding: .day, value: day - 1, to: start) {
                selected = newSelected
            } else {
                selected = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: newMonth)) ?? selected
            }
        }
    }
}

struct DayCell: View {
    let date: Date
    @Binding var selected: Date

    var body: some View {
        let isToday = Calendar.current.isDateInToday(date)
        let isSelected = Calendar.current.isDate(selected, inSameDayAs: date)
        Button {
            selected = Calendar.current.startOfDay(for: date)
        } label: {
            ZStack {
                Circle()
                    .fill(isSelected ? Color.accentColor.opacity(0.2) : .clear)
                Text(DateFormatter.dayFormatter.string(from: date))
                    .font(.subheadline)
                    .foregroundStyle(isSelected ? Color.accentColor : .primary)
            }
            .frame(height: 36)
            .overlay {
                if isToday {
                    Circle().stroke(.orange, lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(date, format: .dateTime.year().month().day())")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private extension DateFormatter {
    static let dayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.calendar = Calendar.current
        df.locale = Locale.current
        df.dateFormat = "d"
        return df
    }()
}

#Preview {
    ContentView()
}

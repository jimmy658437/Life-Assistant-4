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

struct CalendarEvent: Identifiable, Codable {
    var id = UUID()
    var date: Date
    var title: String
    var note: String
    var type: EventType = .schedule
    var location: String = ""
    
    // 💡 新增：用來記錄待辦事項是否已經完成
    var isCompleted: Bool = false
    
    enum EventType: String, Codable, CaseIterable, Identifiable {
        case schedule = "行程"
        case todo = "待辦事項"
        var id: Self { self }
    }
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

import SwiftUI

// MARK: - 首頁整合
struct HomeView: View {
    @EnvironmentObject private var model: AppModel

    private var currencyCode: String { Locale.current.currency?.identifier ?? "TWD" }
    private var totalIncome: Double { model.transactions.filter { $0.kind == .income }.map { $0.amount }.reduce(0, +) }
    private var totalExpense: Double { model.transactions.filter { $0.kind == .expense }.map { $0.amount }.reduce(0, +) }
    private var balance: Double { totalIncome - totalExpense }
    
    private var todayEvents: [CalendarEvent] {
        model.events.filter { Calendar.current.isDateInToday($0.date) }
            .sorted(by: { $0.date < $1.date })
    }

    private var currentDateString: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateFormat = "yyyy年M月d日 EEEE"
        return formatter.string(from: Date())
    }

    init() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        
        let shadow = NSShadow()
        shadow.shadowColor = UIColor.black.withAlphaComponent(0.3)
        shadow.shadowBlurRadius = 0
        shadow.shadowOffset = CGSize(width: 0, height: 0)
        
        appearance.largeTitleTextAttributes = [
            .foregroundColor: UIColor.black,
            .shadow: shadow,
            .font: UIFont.systemFont(ofSize: 45, weight: .heavy)
        ]
        
        appearance.titleTextAttributes = [
            .foregroundColor: UIColor.white,
            .shadow: shadow
        ]
        
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
    }

    var body: some View {
        NavigationStack {
            List {
                // 🌤️ 1. 天氣資訊區塊
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("目前位置")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text("台北市")
                                .font(.title3)
                                .fontWeight(.semibold)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            HStack(alignment: .center, spacing: 8) {
                                Image(systemName: "cloud.sun.fill")
                                    .symbolRenderingMode(.multicolor)
                                    .font(.title)
                                Text("24°C")
                                    .font(.title)
                                    .fontWeight(.bold)
                            }
                            Text("多雲時晴 • 最高 28° 最低 20°")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    // 💡 將日期移到這裡作為 Header，距離就會自然拉近了！
                    Text(currentDateString)
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.black
                            .opacity(0.9))
                        .textCase(nil) // 防止系統預設將 Header 轉成大寫
                        .padding(.bottom, 2) // 透過這個數值可以微調與卡片的距離
                }
                .listRowBackground(Color.white.opacity(0.4).background(.regularMaterial))

                // 📌 2. 現代化收支摘要區塊
                Section {
                    VStack(spacing: 16) {
                        HStack {
                            VStack(alignment: .center, spacing: 6) {
                                Label("收入", systemImage: "arrow.down.left.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(.green)
                                Text(totalIncome, format: .currency(code: currencyCode))
                                    .font(.headline)
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                            
                            Divider()
                                .frame(height: 40)
                            
                            VStack(alignment: .center, spacing: 6) {
                                Label("支出", systemImage: "arrow.up.right.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(.red)
                                Text(totalExpense, format: .currency(code: currencyCode))
                                    .font(.headline)
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                        }
                        Divider()
                        VStack(spacing: 6) {
                            Label("本月結餘", systemImage: "dollarsign.circle.fill")
                                .font(.subheadline)
                                .foregroundStyle(balance >= 0 ? .blue : .orange)
                            
                            Text(balance, format: .currency(code: currencyCode))
                                .font(.title)
                                .fontWeight(.bold)
                                .foregroundStyle(balance >= 0 ? Color.primary : .red)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .padding(.vertical, 8)
                } header: {
                    Text("本月收支摘要")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                }
                .listRowBackground(Color.white.opacity(0.4).background(.regularMaterial))

                // 📌 3. 今日行程與待辦區塊
                Section {
                    if todayEvents.isEmpty {
                        Text("今天沒有任何行程或待辦！🎉")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(todayEvents) { e in
                            HStack {
                                if e.type == .todo {
                                    Button {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                            toggleCompletion(for: e)
                                        }
                                    } label: {
                                        Image(systemName: e.isCompleted ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(e.isCompleted ? .green : .orange)
                                            .frame(width: 24)
                                            .font(.title3)
                                    }
                                    .buttonStyle(.borderless)
                                } else {
                                    Image(systemName: "calendar")
                                        .foregroundStyle(.blue)
                                        .frame(width: 24)
                                }
                                
                                NavigationLink {
                                    if let idx = model.events.firstIndex(where: { $0.id == e.id }) {
                                        EventDetailView(event: Binding(get: { model.events[idx] }, set: { model.events[idx] = $0 })) { deleted in
                                            model.events.removeAll { $0.id == deleted.id }
                                        }
                                    } else {
                                        Text("找不到行程")
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(e.title)
                                            .font(.headline)
                                            .strikethrough(e.type == .todo && e.isCompleted)
                                            .foregroundStyle((e.type == .todo && e.isCompleted) ? .secondary : .primary)
                                        
                                        HStack {
                                            Text(e.date, style: .time)
                                            if !e.location.isEmpty {
                                                Text("•")
                                                Image(systemName: "mappin.and.ellipse")
                                                Text(e.location)
                                            }
                                        }
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    }
                                }
                            }
                        }
                    }
                } header: {
                    Text("今日行程")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                }
                .listRowBackground(Color.white.opacity(0.4).background(.regularMaterial))
            }
            .navigationTitle("今日摘要")
            .scrollContentBackground(.hidden)
            .background(
                Image("background")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
            )
        }
    }
    
    private func toggleCompletion(for event: CalendarEvent) {
        if let index = model.events.firstIndex(where: { $0.id == event.id }) {
            model.events[index].isCompleted.toggle()
        }
    }
}

import SwiftUI

// MARK: - 記帳分頁
struct BudgetView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showingAdd = false
    
    // 📅 用來追蹤目前選擇的月份 (預設為今天)
    @State private var selectedMonth: Date = Date()

    var body: some View {
        NavigationStack {
            List {
                // 📅 月份切換控制列
                Section {
                    HStack {
                        Button {
                            withAnimation { changeMonth(by: -1) }
                        } label: {
                            Image(systemName: "chevron.left.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.blue.opacity(0.8))
                        }
                        .buttonStyle(.plain)
                        
                        Spacer()
                        
                        Text(selectedMonth.formatted(.dateTime.year().month()))
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundStyle(.primary)
                        
                        Spacer()
                        
                        Button {
                            withAnimation { changeMonth(by: 1) }
                        } label: {
                            Image(systemName: "chevron.right.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.blue.opacity(0.8))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 8)
                }
                .listRowBackground(Color.white.opacity(0.5).background(.regularMaterial))

                // 📊 現代化收支總覽區塊
                Section {
                    VStack(spacing: 20) {
                        // 收入與支出左右並排
                        HStack(spacing: 0) {
                            VStack(spacing: 8) {
                                Label("本月收入", systemImage: "arrow.down.left.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(.green)
                                Text(totalIncome, format: .currency(code: currencyCode))
                                    .font(.headline)
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            
                            Divider()
                                .frame(height: 40)
                            
                            VStack(spacing: 8) {
                                Label("本月支出", systemImage: "arrow.up.right.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(.red)
                                Text(totalExpense, format: .currency(code: currencyCode))
                                    .font(.headline)
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        
                        Divider()
                        
                        // 結餘置中放大
                        VStack(spacing: 8) {
                            Text("本月結餘")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(balance, format: .currency(code: currencyCode))
                                .font(.system(size: 32, weight: .heavy, design: .rounded))
                                .foregroundStyle(balance >= 0 ? Color.primary : .red)
                        }
                    }
                    .padding(.vertical, 12)
                }
                .listRowBackground(Color.white.opacity(0.6).background(.regularMaterial))
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

                // 📝 交易明細
                Section {
                    if monthlyTransactions.isEmpty {
                        Text("這個月沒有記帳紀錄 🍃")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 20)
                    } else {
                        ForEach(monthlyTransactions.sorted(by: { $0.date > $1.date })) { item in
                            if let binding = binding(for: item) {
                                NavigationLink {
                                    TransactionDetailView(item: binding) { deleted in
                                        withAnimation {
                                            model.transactions.removeAll { $0.id == deleted.id }
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        // 💡 垂直顏色條：用 Capsule 呈現，高度會自動對齊旁邊的文字
                                        Capsule()
                                            .fill(item.kind == .income ? Color.green : Color.red)
                                            .frame(width: 4)
                                            .padding(.vertical, 2) // 稍微內縮，看起來更精緻
                                        
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(item.title)
                                                .font(.headline)
                                            Text(item.date, style: .date)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Text(item.amount, format: .currency(code: currencyCode))
                                            .font(.callout)
                                            .fontWeight(.semibold)
                                            // 金額部分保留顏色區分
                                            .foregroundStyle(item.kind == .income ? .green : .primary)
                                    }
                                }
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel("\(item.title), \(item.date.formatted(date: .abbreviated, time: .omitted)), \(item.kind == .income ? "收入" : "支出") \(Int(item.amount))")
                            }
                        }
                        .onDelete(perform: delete)
                    }
                } header: {
                    Text("明細紀錄")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.primary)
                }
                .listRowBackground(Color.white.opacity(0.5).background(.regularMaterial))
                
                // 預留底部空間給浮動按鈕，避免最後一筆被擋住
                Color.clear.frame(height: 80).listRowBackground(Color.clear)
            }
            .navigationTitle("記帳")
            .scrollContentBackground(.hidden)
            .background(
                LinearGradient(
                    colors: [Color.blue.opacity(0.3), Color.yellow.opacity(0.2)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .safeAreaInset(edge: .bottom) {
                bottomControlBar
            }
            .sheet(isPresented: $showingAdd) {
                AddTransactionView { newItem in
                    withAnimation {
                        model.transactions.append(newItem)
                    }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }
    
    // MARK: - 底部控制列 View
    private var bottomControlBar: some View {
        HStack(spacing: 20) {
            if !isCurrentMonth {
                Button {
                    withAnimation { selectedMonth = Date() }
                } label: {
                    HStack {
                        Image(systemName: "arrow.uturn.backward.circle")
                        Text("回本月")
                    }
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Color.secondary.opacity(0.8), in: Capsule())
                    .shadow(color: .black.opacity(0.15), radius: 5, y: 3)
                }
                .transition(.scale.combined(with: .opacity))
            }
            
            Button {
                showingAdd = true
            } label: {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("新增紀錄")
                }
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(Color.blue, in: Capsule())
                .shadow(color: .blue.opacity(0.3), radius: 8, y: 4)
            }
        }
        .padding(.bottom, 8)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isCurrentMonth)
    }

    // MARK: - Helper Methods & Properties
    
    private var currencyCode: String { Locale.current.currency?.identifier ?? "TWD" }
    
    private var monthlyTransactions: [TransactionItem] {
        model.transactions.filter { item in
            Calendar.current.isDate(item.date, equalTo: selectedMonth, toGranularity: .month)
        }
    }

    private var totalIncome: Double { monthlyTransactions.filter { $0.kind == .income }.map { $0.amount }.reduce(0, +) }
    private var totalExpense: Double { monthlyTransactions.filter { $0.kind == .expense }.map { $0.amount }.reduce(0, +) }
    private var balance: Double { totalIncome - totalExpense }

    private var isCurrentMonth: Bool {
        Calendar.current.isDate(selectedMonth, equalTo: Date(), toGranularity: .month)
    }

    private func changeMonth(by value: Int) {
        if let newMonth = Calendar.current.date(byAdding: .month, value: value, to: selectedMonth) {
            selectedMonth = newMonth
        }
    }

    private func delete(at offsets: IndexSet) {
        let sorted = monthlyTransactions.sorted(by: { $0.date > $1.date })
        for index in offsets {
            let id = sorted[index].id
            model.transactions.removeAll { $0.id == id }
        }
    }

    private func binding(for item: TransactionItem) -> Binding<TransactionItem>? {
        return Binding(
            get: {
                if let index = model.transactions.firstIndex(where: { $0.id == item.id }) {
                    return model.transactions[index]
                }
                return item
            },
            set: { newValue in
                if let index = model.transactions.firstIndex(where: { $0.id == item.id }) {
                    model.transactions[index] = newValue
                }
            }
        )
    }
}

// MARK: - 新增記帳紀錄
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

// MARK: - 記帳明細與編輯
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
                    .onChange(of: amountText) { oldValue, newValue in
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
                } label: {
                    HStack {
                        Spacer()
                        Text("刪除紀錄")
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle("明細編輯")
        .navigationBarTitleDisplayMode(.inline)
    }
}

import SwiftUI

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
                        if eventsForSelected.isEmpty {
                            Text("這天沒有任何項目")
                                .foregroundStyle(.secondary)
                                .listRowBackground(Color.white.opacity(0.4).background(.regularMaterial))
                        } else {
                            ForEach(eventsForSelected) { event in
                                if let binding = binding(for: event) {
                                    HStack {
                                        // 💡 互動式圖示區塊
                                        if event.type == .todo {
                                            Button {
                                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                                    toggleCompletion(for: event)
                                                }
                                            } label: {
                                                Image(systemName: event.isCompleted ? "checkmark.circle.fill" : "circle")
                                                    .foregroundStyle(event.isCompleted ? .green : .orange)
                                                    .frame(width: 24)
                                                    .font(.title3)
                                            }
                                            .buttonStyle(.borderless)
                                        } else {
                                            Image(systemName: "calendar")
                                                .foregroundStyle(.blue)
                                                .frame(width: 24)
                                        }
                                        
                                        // 💡 點擊文字區塊進入明細頁面
                                        NavigationLink {
                                            EventDetailView(event: binding) { deleted in
                                                model.events.removeAll { $0.id == deleted.id }
                                            }
                                        } label: {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(event.title)
                                                    .font(.headline)
                                                    .strikethrough(event.type == .todo && event.isCompleted)
                                                    .foregroundStyle((event.type == .todo && event.isCompleted) ? .secondary : .primary)
                                                
                                                HStack {
                                                    Text(event.date, style: .time)
                                                    if !event.location.isEmpty {
                                                        Text("•")
                                                        Image(systemName: "mappin.and.ellipse")
                                                        Text(event.location)
                                                    }
                                                }
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                            }
                                        }
                                    }
                                }
                            }
                            .onDelete(perform: delete)
                            .listRowBackground(Color.white.opacity(0.4).background(.regularMaterial))
                        }
                    }
                    
                    // 預留底部空間給浮動按鈕
                    Color.clear.frame(height: 80).listRowBackground(Color.clear)
                }
            }
            .navigationTitle("行事曆")
            .scrollContentBackground(.hidden)
            .background(
                LinearGradient(
                    colors: [Color.blue.opacity(0.3), Color.yellow.opacity(0.2)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            // 💡 拿掉 Toolbar，改用 safeAreaInset 放置底部按鈕
            .safeAreaInset(edge: .bottom) {
                bottomControlBar
            }
            .sheet(isPresented: $showingCreate) {
                CreateEventView(defaultDate: selectedDate) { newEvent in
                    withAnimation {
                        model.events.append(newEvent)
                    }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }
    
    // MARK: - 底部控制列 View
    private var bottomControlBar: some View {
        HStack {
            Spacer()
            Button {
                showingCreate = true
            } label: {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("新增項目")
                }
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(Color.blue, in: Capsule())
                .shadow(color: .blue.opacity(0.3), radius: 8, y: 4)
            }
            Spacer()
        }
        .padding(.bottom, 8)
    }

    private var eventsForSelected: [CalendarEvent] {
        model.events.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
            .sorted(by: { $0.date < $1.date })
    }

    private func delete(at offsets: IndexSet) {
        let filtered = eventsForSelected
        for index in offsets {
            let id = filtered[index].id
            model.events.removeAll { $0.id == id }
        }
    }
    
    private func toggleCompletion(for event: CalendarEvent) {
        if let index = model.events.firstIndex(where: { $0.id == event.id }) {
            model.events[index].isCompleted.toggle()
        }
    }

    private func binding(for event: CalendarEvent) -> Binding<CalendarEvent>? {
        guard let index = model.events.firstIndex(where: { $0.id == event.id }) else { return nil }
        return Binding(get: { model.events[index] }, set: { model.events[index] = $0 })
    }
}

// MARK: - 事件明細與編輯
struct EventDetailView: View {
    @Binding var event: CalendarEvent
    var onDelete: (CalendarEvent) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("詳細資訊") {
                Picker("分類", selection: $event.type) {
                    ForEach(CalendarEvent.EventType.allCases) { type in
                        Text(type.rawValue).tag(type)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.vertical, 4)
                
                TextField("名稱", text: $event.title)
                DatePicker("日期與時間", selection: $event.date)
                
                HStack {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(.secondary)
                    TextField("地點 (選填)", text: $event.location)
                }
                
                if event.type == .todo {
                    Toggle("已完成", isOn: $event.isCompleted)
                        .tint(.green)
                }
            }
            
            Section("備忘錄") {
                TextField("輸入備註...", text: $event.note, axis: .vertical)
                    .lineLimit(4...8)
            }
            
            Section {
                Button(role: .destructive) {
                    onDelete(event)
                    dismiss()
                } label: {
                    HStack {
                        Spacer()
                        Text("刪除項目")
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle(event.type.rawValue)
        // 💡 編輯明細頁面保留 .inline，讓內容不會被大標題往下擠
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 新增事件
struct CreateEventView: View {
    var defaultDate: Date
    var onCreate: (CalendarEvent) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var type: CalendarEvent.EventType = .schedule
    @State private var title: String = ""
    @State private var date: Date
    @State private var location: String = ""
    @State private var note: String = ""

    init(defaultDate: Date, onCreate: @escaping (CalendarEvent) -> Void) {
        self.defaultDate = defaultDate
        self.onCreate = onCreate
        _date = State(initialValue: defaultDate)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("分類", selection: $type) {
                        ForEach(CalendarEvent.EventType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.vertical, 4)
                }
                
                Section("基本資訊") {
                    TextField("標題", text: $title)
                    DatePicker("日期與時間", selection: $date)
                    
                    HStack {
                        Image(systemName: "mappin.and.ellipse").foregroundStyle(.secondary)
                        TextField("地點 (選填)", text: $location)
                    }
                }
                
                Section("備忘錄") {
                    TextField("輸入備註...", text: $note, axis: .vertical)
                        .lineLimit(4...8)
                }
            }
            .navigationTitle(type == .schedule ? "新行程" : "新待辦")
            // 💡 移除了 .navigationBarTitleDisplayMode(.inline)，變成大標題樣式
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
        let event = CalendarEvent(
            date: date,
            title: title,
            note: note,
            type: type,
            location: location,
            isCompleted: false
        )
        onCreate(event)
        dismiss()
    }
}

// MARK: - 月曆視圖
struct MonthGrid: View {
    @Binding var selected: Date
    @State private var currentMonthAnchor = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date()))!

    private var daysInMonth: [Date] {
        let cal = Calendar.current
        guard let range = cal.range(of: .day, in: .month, for: currentMonthAnchor) else { return [] }
        let startOfMonth = currentMonthAnchor
        let firstWeekday = cal.component(.weekday, from: startOfMonth)
        // 台灣習慣通常以星期一為一週的第一天
        let leadingBlanks = (firstWeekday + 6) % 7
        let dates: [Date] = range.compactMap { day -> Date? in
            cal.date(byAdding: DateComponents(day: day - 1), to: startOfMonth)
        }
        let blanks = Array(repeating: Date.distantPast, count: leadingBlanks)
        return blanks + dates
    }

    var body: some View {
        VStack(spacing: 16) {
            // 📅 月份切換頭部
            HStack {
                Button {
                    withAnimation(.easeInOut) { shiftMonth(-1) }
                } label: {
                    Image(systemName: "chevron.left.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.blue.opacity(0.8))
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Text(currentMonthAnchor, format: .dateTime.year().month())
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundStyle(.primary)
                
                Spacer()
                
                Button {
                    withAnimation(.easeInOut) { shiftMonth(1) }
                } label: {
                    Image(systemName: "chevron.right.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.blue.opacity(0.8))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 4)
            .padding(.top, 8)

            // 📅 日期網格
            let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)
            LazyVGrid(columns: columns, spacing: 12) {
                // 星期標題
                ForEach(["一","二","三","四","五","六","日"], id: \.self) { w in
                    Text(w)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                }
                
                // 實際日期
                ForEach(daysInMonth, id: \.self) { date in
                    if date == Date.distantPast {
                        Color.clear.frame(height: 40)
                    } else {
                        DayCell(date: date, selected: $selected)
                    }
                }
            }
        }
        .padding(16)
        // 💡 現代化毛玻璃卡片背景
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.white.opacity(0.6)) // 第一層：半透明白色
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24)) // 第二層：毛玻璃材質
                .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 4) // 第三層：柔和陰影
        )
        .padding(.horizontal)
    }

    private func shiftMonth(_ delta: Int) {
        if let newMonth = Calendar.current.date(byAdding: .month, value: delta, to: currentMonthAnchor) {
            currentMonthAnchor = newMonth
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

// MARK: - 日期按鈕
struct DayCell: View {
    let date: Date
    @Binding var selected: Date

    var body: some View {
        let isToday = Calendar.current.isDateInToday(date)
        let isSelected = Calendar.current.isDate(selected, inSameDayAs: date)
        
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                selected = Calendar.current.startOfDay(for: date)
            }
        } label: {
            Text(DateFormatter.dayFormatter.string(from: date))
                // 💡 使用圓潤字體，並針對狀態調整粗細
                .font(.system(size: 16, weight: isSelected || isToday ? .bold : .medium, design: .rounded))
                .foregroundStyle(isSelected ? .white : (isToday ? .blue : .primary))
                .frame(width: 40, height: 40)
                .background {
                    if isSelected {
                        // 選取狀態：帶有立體陰影的藍色實心圓
                        Circle()
                            .fill(Color.blue)
                            .shadow(color: .blue.opacity(0.4), radius: 4, y: 2)
                    } else if isToday {
                        // 今天狀態：淡淡的藍色背景，取代原本生硬的邊框
                        Circle()
                            .fill(Color.blue.opacity(0.15))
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

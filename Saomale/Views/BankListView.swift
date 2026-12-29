import SwiftUI

/// 题库列表：切换 / 改名 / 删除（首页与「我的」共用）
struct BankListView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss

    @State private var renamingBank: QuestionBank?
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                List {
                    ForEach(store.data.banks) { bank in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(bank.name)
                                    .font(.headline)
                                    .lineLimit(1)
                                Text("\(bank.questions.count) 道题 · 已会 \(bank.count(of: .mastered)) · 标星 \(bank.count(of: .one) + bank.count(of: .two) + bank.count(of: .three))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if bank.id == store.currentBank?.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .font(.title3)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            store.switchBank(to: bank.id)
                            dismiss()
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                store.deleteBank(id: bank.id)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                            Button {
                                renamingBank = bank
                                newName = bank.name
                            } label: {
                                Label("改名", systemImage: "pencil")
                            }
                            .tint(.orange)
                        }
                        .listRowBackground(Color.white.opacity(0.35))
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("更换题库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .alert("题库改名", isPresented: Binding(
                get: { renamingBank != nil },
                set: { if !$0 { renamingBank = nil } }
            )) {
                TextField("题库名称", text: $newName)
                Button("取消", role: .cancel) { renamingBank = nil }
                Button("保存") {
                    if let bank = renamingBank {
                        store.renameBank(id: bank.id, to: newName)
                    }
                    renamingBank = nil
                }
            }
        }
    }
}

import SwiftUI

struct MineView: View {
    @EnvironmentObject var store: Store
    @State private var showBankList = false

    private var bank: QuestionBank? { store.currentBank }

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "扫码了 v\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        // 题库切换入口
                        Button {
                            showBankList = true
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "books.vertical.fill")
                                    .font(.title3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("当前题库")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(bank?.name ?? "无")
                                        .font(.headline)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text("更换")
                                    .font(.subheadline.weight(.semibold))
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(18)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .glassCard(cornerRadius: 26)

                        // 上半屏四档大卡片
                        if let bank {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14),
                                                GridItem(.flexible(), spacing: 14)],
                                      spacing: 14) {
                                ForEach(Tier.displayTiers) { tier in
                                    NavigationLink {
                                        TierListView(bankID: bank.id, tier: tier)
                                    } label: {
                                        tierCard(bank: bank, tier: tier)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Text("共 \(bank.questions.count) 题 · 未评 \(bank.count(of: .unrated)) 题")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }

                        // 设置
                        VStack(spacing: 0) {
                            Toggle(isOn: Binding(
                                get: { store.alwaysShowAnswer },
                                set: { store.alwaysShowAnswer = $0 }
                            )) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("一直显示答案解析")
                                        .font(.body.weight(.medium))
                                    Text("开着时每道题默认展开答案；关掉则手动点「显示答案解析」")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(18)

                            Divider().padding(.horizontal, 18)

                            HStack {
                                Text("版本")
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(versionText)
                                    .font(.subheadline.weight(.medium))
                            }
                            .padding(18)
                        }
                        .glassCard(cornerRadius: 26)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("我的")
            .sheet(isPresented: $showBankList) {
                BankListView()
            }
        }
    }

    private func tierCard(bank: QuestionBank, tier: Tier) -> some View {
        VStack(spacing: 10) {
            if tier == .mastered {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(.green)
            } else {
                HStack(spacing: 3) {
                    ForEach(1...3, id: \.self) { i in
                        Image(systemName: i <= tier.starCount ? "star.fill" : "star")
                            .font(.system(size: 22))
                            .foregroundStyle(i <= tier.starCount
                                             ? Color.orange
                                             : Color.secondary.opacity(0.4))
                    }
                }
                .frame(height: 34)
            }
            Text(tier.title)
                .font(.headline)
            Text("\(bank.count(of: tier)) 题")
                .font(.title3.weight(.bold))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 158)
        .contentShape(Rectangle())
        .glassCard(cornerRadius: 28)
    }
}

// MARK: - 某一档的题目列表

struct TierListView: View {
    @EnvironmentObject var store: Store
    let bankID: UUID
    let tier: Tier

    private var questions: [Question] {
        store.data.banks.first(where: { $0.id == bankID })?
            .questions.filter { $0.tier == tier } ?? []
    }

    var body: some View {
        ZStack {
            AppBackground()
            if questions.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "tray")
                        .font(.system(size: 44))
                        .foregroundStyle(.secondary)
                    Text("这一档还没有题目")
                        .font(.headline)
                    Text("在首页刷题时左滑或点星星，题目就会分到对应档位。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(28)
            } else {
                List {
                    ForEach(questions) { question in
                        NavigationLink {
                            QuestionDetailView(bankID: bankID, questionID: question.id)
                        } label: {
                            Text(question.stem)
                                .font(.subheadline)
                                .lineLimit(3)
                                .padding(.vertical, 4)
                        }
                        .listRowBackground(Color.white.opacity(0.35))
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("\(tier.title)（\(questions.count) 题）")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 单题复习：看答案、改档位

struct QuestionDetailView: View {
    @EnvironmentObject var store: Store
    let bankID: UUID
    let questionID: UUID

    @State private var showAnswer = false

    private var question: Question? {
        store.data.banks.first(where: { $0.id == bankID })?
            .questions.first(where: { $0.id == questionID })
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                if let question {
                    VStack(alignment: .leading, spacing: 18) {
                        Text(question.stem)
                            .font(.title3)
                            .lineSpacing(6)
                            .textSelection(.enabled)

                        if !question.answer.isEmpty {
                            if showAnswer {
                                Divider()
                                Text(question.answer)
                                    .font(.body)
                                    .lineSpacing(5)
                                    .foregroundStyle(.primary.opacity(0.85))
                                    .textSelection(.enabled)
                                Button("隐藏答案解析") {
                                    withAnimation { showAnswer = false }
                                }
                                .font(.subheadline.weight(.semibold))
                            } else {
                                Button {
                                    withAnimation { showAnswer = true }
                                } label: {
                                    Label("显示答案解析", systemImage: "eye.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 10)
                                }
                                .glassCard(cornerRadius: 18)
                            }
                        }

                        Divider()

                        Text("当前档位：\(question.tier.title)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 18) {
                            Button {
                                store.setTier(bankID: bankID, questionID: questionID, tier: .mastered)
                            } label: {
                                Label("已会", systemImage: "checkmark.seal.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                            }
                            .glassCard(cornerRadius: 18)

                            StarPicker(stars: Binding(
                                get: { question.tier.starCount },
                                set: { newStars in
                                    store.setTier(bankID: bankID,
                                                  questionID: questionID,
                                                  tier: Tier.fromStars(newStars))
                                }
                            ), size: 28)
                        }
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(cornerRadius: 30)
                    .padding(16)
                } else {
                    Text("题目不存在（可能已被删除）")
                        .foregroundStyle(.secondary)
                        .padding(28)
                }
            }
        }
        .navigationTitle("复习")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            showAnswer = store.alwaysShowAnswer
        }
    }
}

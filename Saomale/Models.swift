import Foundation

/// 题目档位：未评 / 已会 / 一星 / 二星 / 三星
enum Tier: String, Codable, CaseIterable, Identifiable {
    case unrated
    case mastered
    case one
    case two
    case three

    var id: String { rawValue }

    var title: String {
        switch self {
        case .unrated: return "未评"
        case .mastered: return "已会"
        case .one: return "一星"
        case .two: return "二星"
        case .three: return "三星"
        }
    }

    /// 星数（已会/未评为 0）
    var starCount: Int {
        switch self {
        case .one: return 1
        case .two: return 2
        case .three: return 3
        case .unrated, .mastered: return 0
        }
    }

    static func fromStars(_ stars: Int) -> Tier {
        switch stars {
        case 1: return .one
        case 2: return .two
        case 3: return .three
        default: return .mastered
        }
    }

    /// 「我的」里展示的四档
    static let displayTiers: [Tier] = [.mastered, .one, .two, .three]
}

struct Question: Identifiable, Codable, Equatable {
    var id: UUID
    var stem: String
    var answer: String
    var tier: Tier

    init(id: UUID = UUID(), stem: String, answer: String = "", tier: Tier = .unrated) {
        self.id = id
        self.stem = stem
        self.answer = answer
        self.tier = tier
    }
}

struct QuestionBank: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var questions: [Question]
    var createdAt: Date

    init(id: UUID = UUID(), name: String, questions: [Question], createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.questions = questions
        self.createdAt = createdAt
    }

    func count(of tier: Tier) -> Int {
        questions.filter { $0.tier == tier }.count
    }
}

struct AppData: Codable {
    var banks: [QuestionBank]
    var currentBankID: UUID?
    var alwaysShowAnswer: Bool

    static var sample: AppData {
        let bank = QuestionBank(name: "示例题库", questions: [
            Question(stem: "1. 中国的首都是哪里？\nA. 上海\nB. 北京\nC. 广州\nD. 深圳",
                     answer: "答案：B\n解析：北京是中华人民共和国的首都。"),
            Question(stem: "2. 水的化学式是什么？\nA. CO₂\nB. O₂\nC. H₂O\nD. NaCl",
                     answer: "答案：C\n解析：一个水分子由两个氢原子和一个氧原子构成。"),
            Question(stem: "3. 判断题：地球是太阳系中离太阳最近的行星。（ ）",
                     answer: "答案：错误\n解析：离太阳最近的是水星。"),
            Question(stem: "4. 1 + 1 × 2 = ？\nA. 4\nB. 3\nC. 2\nD. 6",
                     answer: "答案：B\n解析：先乘除后加减，1×2=2，1+2=3。"),
            Question(stem: "5. 简答题：请说出一年四季的名称。",
                     answer: "答案：春、夏、秋、冬。")
        ])
        return AppData(banks: [bank], currentBankID: bank.id, alwaysShowAnswer: false)
    }
}

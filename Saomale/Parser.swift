import Foundation
import PDFKit
import Compression

enum ImportError: LocalizedError {
    case unsupportedType(String)
    case unreadable
    case noText

    var errorDescription: String? {
        switch self {
        case .unsupportedType(let ext):
            return "不支持 .\(ext) 文件，请选择 PDF、Word(.docx) 或 TXT 文件。"
        case .unreadable:
            return "文件读取失败，请确认文件没有损坏。"
        case .noText:
            return "没有从文件里提取到文字。扫描版 PDF（图片）暂时无法识别，请换文字版文件。"
        }
    }
}

/// 文档解析 + 切题。全部在本地完成，不联网。
enum DocumentParser {

    // MARK: - 入口

    static func parse(url: URL) throws -> [Question] {
        let text = try extractText(url: url)
        let questions = splitQuestions(text)
        if questions.isEmpty { throw ImportError.noText }
        return questions
    }

    static func extractText(url: URL) throws -> String {
        switch url.pathExtension.lowercased() {
        case "pdf":
            guard let doc = PDFDocument(url: url) else { throw ImportError.unreadable }
            var parts: [String] = []
            for i in 0..<doc.pageCount {
                if let page = doc.page(at: i), let s = page.string {
                    parts.append(s)
                }
            }
            let text = parts.joined(separator: "\n")
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw ImportError.noText
            }
            return text
        case "docx":
            let data = try Data(contentsOf: url)
            guard let xmlData = ZipReader.extractEntry(named: "word/document.xml", from: data),
                  let xml = String(data: xmlData, encoding: .utf8) else {
                throw ImportError.unreadable
            }
            return docxXMLToText(xml)
        case "txt", "text", "md":
            let data = try Data(contentsOf: url)
            if let s = String(data: data, encoding: .utf8) { return s }
            if let s = String(data: data, encoding: .utf16) { return s }
            // 常见中文 Windows 文本是 GBK/GB18030
            let gb = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
                CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
            if let s = String(data: data, encoding: gb) { return s }
            throw ImportError.unreadable
        default:
            throw ImportError.unsupportedType(url.pathExtension)
        }
    }

    /// word/document.xml → 纯文本：段落换行、制表符保留、去掉其余标签。
    static func docxXMLToText(_ xml: String) -> String {
        var s = xml
        s = s.replacingOccurrences(of: "</w:p>", with: "\n")
        s = s.replacingOccurrences(of: "<w:br/>", with: "\n")
        s = s.replacingOccurrences(of: "<w:br />", with: "\n")
        s = s.replacingOccurrences(of: "<w:tab/>", with: "\t")
        s = s.replacingOccurrences(of: "<w:tab />", with: "\t")
        // 去掉所有 XML 标签
        if let regex = try? NSRegularExpression(pattern: "<[^>]+>") {
            s = regex.stringByReplacingMatches(
                in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "")
        }
        // 还原 XML 实体
        let entities = ["&lt;": "<", "&gt;": ">", "&quot;": "\"",
                        "&apos;": "'", "&amp;": "&"]
        for (k, v) in entities {
            s = s.replacingOccurrences(of: k, with: v)
        }
        return s
    }

    // MARK: - 切题

    /// 行首题号模式：1. / 1、/ 1) / （1）/ (1) / 第1题 / 一、
    private static let questionStartRegex = try! NSRegularExpression(
        pattern: #"^\s*(?:第\s*(\d+)\s*[题、.．)]|(\d+)\s*[.、．)]|[（(]\s*(\d+)\s*[）)]|([一二三四五六七八九十百]+)\s*[、.．])\s*"#)

    /// 题型标题行，如「一、选择题」「二、判断题（每题2分）」，跳过不切成题
    private static let sectionHeadingRegex = try! NSRegularExpression(
        pattern: #"^\s*[一二三四五六七八九十百]+\s*[、.．]\s*\S{0,12}(?:题|部分)\s*(?:[（(].*[）)])?\s*$"#)

    private static let answerMarkers = [
        "【答案】", "【参考答案】", "参考答案：", "参考答案:",
        "答案：", "答案:", "【解析】", "解析：", "解析:",
        "【详解】", "详解：", "详解:"
    ]

    static func splitQuestions(_ rawText: String) -> [Question] {
        let normalized = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")

        var chunks: [String] = []
        var current: [String] = []
        var lastArabicNumber: Int? = nil

        func flush() {
            let text = current.joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { chunks.append(text) }
            current = []
        }

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                if !current.isEmpty { current.append("") }
                continue
            }
            // 题型标题行：结束上一题，标题本身丢弃，阿拉伯题号重新计数
            if sectionHeadingRegex.firstMatch(
                in: line, range: NSRange(line.startIndex..., in: line)) != nil {
                flush()
                lastArabicNumber = nil
                continue
            }
            if let number = questionStartNumber(in: line) {
                // 阿拉伯题号做顺序校验：只接受顺延的题号或从 1 重新开始（新题型），
                // 避免把解析里的小编号（如步骤 3.）误切成新题。
                let isSequential: Bool
                if let n = number {
                    if let last = lastArabicNumber {
                        isSequential = (n == last + 1) || (n == 1)
                    } else {
                        isSequential = true
                    }
                    if isSequential { lastArabicNumber = n }
                } else {
                    // 中文数字题号（一、二、…）不做顺序校验
                    isSequential = true
                }
                if isSequential && !current.isEmpty {
                    flush()
                }
            }
            current.append(line)
        }
        flush()

        // 没切出题号时，整篇作为一道题（预览页可删除/合并）
        let sourceChunks = chunks.isEmpty
            ? [normalized.trimmingCharacters(in: .whitespacesAndNewlines)]
            : chunks

        return sourceChunks
            .filter { !$0.isEmpty }
            .map { chunk in
                let (stem, answer) = splitAnswer(chunk)
                return Question(stem: stem, answer: answer)
            }
    }

    /// 返回题号：外层 nil = 不是题号行；内层 nil = 中文数字题号；内层有值 = 阿拉伯题号
    private static func questionStartNumber(in line: String) -> Int?? {
        let range = NSRange(line.startIndex..., in: line)
        guard let match = questionStartRegex.firstMatch(in: line, range: range) else {
            return nil
        }
        // 捕获组 1/2/3 是阿拉伯数字，组 4 是中文数字
        for group in 1...3 {
            let r = match.range(at: group)
            if r.location != NSNotFound,
               let swiftRange = Range(r, in: line),
               let n = Int(line[swiftRange]) {
                // 题号一般不会超过 999，且行首数字后跟小数点多半是小数/步骤号，
                // 顺序校验会再过滤一层。
                return n
            }
        }
        return .some(nil)
    }

    /// 把「答案/解析」部分从题干里拆出来
    static func splitAnswer(_ chunk: String) -> (stem: String, answer: String) {
        var earliest: String.Index? = nil
        for marker in answerMarkers {
            if let r = chunk.range(of: marker) {
                if earliest == nil || r.lowerBound < earliest! {
                    earliest = r.lowerBound
                }
            }
        }
        guard let cut = earliest else {
            return (chunk.trimmingCharacters(in: .whitespacesAndNewlines), "")
        }
        let stem = String(chunk[..<cut]).trimmingCharacters(in: .whitespacesAndNewlines)
        let answer = String(chunk[cut...]).trimmingCharacters(in: .whitespacesAndNewlines)
        // 题干为空说明整块都是答案，保留原文避免丢内容
        if stem.isEmpty {
            return (chunk.trimmingCharacters(in: .whitespacesAndNewlines), "")
        }
        return (stem, answer)
    }
}

// MARK: - 最小 ZIP 读取（给 .docx 用，iOS 无内置 unzip）

enum ZipReader {

    /// 从 ZIP 数据中取出指定条目（支持 stored 与 deflate 两种压缩方式）
    static func extractEntry(named name: String, from data: Data) -> Data? {
        guard let eocd = findEndOfCentralDirectory(in: data) else { return nil }
        let cdOffset = Int(readUInt32(data, at: eocd + 16))
        let cdCount = Int(readUInt16(data, at: eocd + 10))

        var pos = cdOffset
        for _ in 0..<cdCount {
            guard pos + 46 <= data.count,
                  readUInt32(data, at: pos) == 0x0201_4b50 else { return nil }
            let method = readUInt16(data, at: pos + 10)
            let compressedSize = Int(readUInt32(data, at: pos + 20))
            let uncompressedSize = Int(readUInt32(data, at: pos + 24))
            let nameLength = Int(readUInt16(data, at: pos + 28))
            let extraLength = Int(readUInt16(data, at: pos + 30))
            let commentLength = Int(readUInt16(data, at: pos + 32))
            let localHeaderOffset = Int(readUInt32(data, at: pos + 42))
            let nameStart = pos + 46
            guard nameStart + nameLength <= data.count else { return nil }
            let entryName = String(decoding: data[nameStart..<(nameStart + nameLength)], as: UTF8.self)

            if entryName == name {
                return readEntryData(data: data,
                                     localHeaderOffset: localHeaderOffset,
                                     method: method,
                                     compressedSize: compressedSize,
                                     uncompressedSize: uncompressedSize)
            }
            pos = nameStart + nameLength + extraLength + commentLength
        }
        return nil
    }

    private static func readEntryData(data: Data,
                                      localHeaderOffset: Int,
                                      method: UInt16,
                                      compressedSize: Int,
                                      uncompressedSize: Int) -> Data? {
        let pos = localHeaderOffset
        guard pos + 30 <= data.count,
              readUInt32(data, at: pos) == 0x0403_4b50 else { return nil }
        let nameLength = Int(readUInt16(data, at: pos + 26))
        let extraLength = Int(readUInt16(data, at: pos + 28))
        let dataStart = pos + 30 + nameLength + extraLength
        guard dataStart + compressedSize <= data.count else { return nil }
        let compressed = data[dataStart..<(dataStart + compressedSize)]

        switch method {
        case 0: // stored，未压缩
            return Data(compressed)
        case 8: // deflate，用 Compression 框架解压
            return inflate(Data(compressed), expectedSize: uncompressedSize)
        default:
            return nil
        }
    }

    private static func inflate(_ data: Data, expectedSize: Int) -> Data? {
        guard expectedSize > 0 else { return Data() }
        var destination = Data(count: expectedSize)
        let decodedCount: Int = destination.withUnsafeMutableBytes { dstBuffer in
            data.withUnsafeBytes { srcBuffer in
                guard let dst = dstBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self),
                      let src = srcBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self) else {
                    return 0
                }
                // COMPRESSION_ZLIB 在 Apple Compression 框架中处理的是
                // 原始 DEFLATE 流（RFC 1951），正好对应 ZIP 的 deflate 条目。
                return compression_decode_buffer(
                    dst, expectedSize, src, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard decodedCount == expectedSize else { return nil }
        return destination
    }

    private static func findEndOfCentralDirectory(in data: Data) -> Int? {
        // EOCD 记录在文件尾部，注释最长 65535 字节
        let minSize = 22
        guard data.count >= minSize else { return nil }
        let searchStart = max(0, data.count - minSize - 65_535)
        var i = data.count - minSize
        while i >= searchStart {
            if readUInt32(data, at: i) == 0x0605_4b50 {
                return i
            }
            i -= 1
        }
        return nil
    }

    private static func readUInt16(_ data: Data, at offset: Int) -> UInt16 {
        guard offset + 2 <= data.count else { return 0 }
        return UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func readUInt32(_ data: Data, at offset: Int) -> UInt32 {
        guard offset + 4 <= data.count else { return 0 }
        return UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }
}

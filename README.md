# 扫码了

一个 iOS 复习刷题 App（SwiftUI，iOS 17+）。导入 PDF / Word / TXT 题库，自动按题号切成一道一道题目，左滑刷题、点星星标记理解程度，弱项集中在「我的」里复习。纯本地、不登录、不联网。

## 功能

- **底部三页签**：首页 / 导入 / 我的，液态玻璃风格（半透明材质 + 高光描边，兼容 iOS 17）。
- **首页刷题**：当前题库题目全屏卡片展示，右上角三颗星可点选（1/2/3 星，再点取消）。
  - 左滑 = 下一题：没点星 = 标记「已会」；点了几颗 = 标记几星档位。卡片跟手滑动、滑出动画。
  - 题目下方「显示答案解析」按钮，点击展开答案/解析。
  - 左上角「更换题库」：弹出已导入题库列表，可切换、改名（左滑）、删除（左滑）。
- **我的**：上半屏四个大卡片（已会 / 一星 / 二星 / 三星，显示题数），点进看该档题目列表，可点开复习、改档位；题库切换入口（四卡片随当前题库变化）；「一直显示答案解析」开关（开着则每题默认展开答案）；版本号显示。
- **导入**：文件选择器选 PDF / Word(.docx) / TXT，手机本地解析：
  - PDF 用 PDFKit 提取文本；docx 内置最小 ZIP 解析读 `word/document.xml`；TXT 直接读（支持 UTF-8 / UTF-16 / GB18030）。
  - 按题号切题：行首 `1.` / `1、` / `1)` / `（1）` / `一、` 等；「答案：」「解析：」「【答案】」等标记后内容拆到答案区。
  - 切完进预览页：可删除误切的题（左滑）、合并相邻题、改题库名（默认文件名），确认后保存并切换为当前题库。
  - 扫描版 PDF（图片）提取不到文字，会明确报错，请用文字版文件。
- **数据**：题库、题目、档位、设置以 JSON 存在 App 的 Documents 目录。Bundle ID 固定 `com.saomale.app`，覆盖安装升级不丢数据（卸载会丢）。
- **示例题库**：首次打开内置 5 道示例题，可直接体验滑动和星星。

## 编译出 IPA（GitHub Actions 云端，无需 Mac）

1. 把本目录推到一个 GitHub 仓库（`project.yml`、`Saomale/`、`.github/` 都在仓库根目录）。
2. 打开仓库的 **Actions** 页，运行 **Build unsigned IPA**（push 到 `main` 分支也会自动触发）。
3. 构建成功后，在该次运行的 **Artifacts** 里下载 `Saomale-unsigned-ipa`，解压得到 `Saomale-unsigned.ipa`（未签名）。
4. 用自己的企业证书签名后安装到 iPhone。

本地有 Mac 时也可以：`brew install xcodegen && xcodegen generate`，再用 Xcode 打开 `Saomale.xcodeproj` 运行（scheme 名 `Saomale`，App 显示名「扫码了」）。

## 升级版本（打补丁）

改 `project.yml` 里两处，然后重新跑 Actions、覆盖安装新 IPA 即可，数据不丢：

```yaml
MARKETING_VERSION: "1.01"   # 对外版本号，如 1.0 → 1.01 → 1.02
CURRENT_PROJECT_VERSION: "2" # 构建号，每次 +1
```

## 目录结构

```
saomale/
├── project.yml                  # XcodeGen 配置（Bundle ID / 版本号在这里改）
├── .github/workflows/build-ipa.yml
├── AppIcon-1024.png             # 图标原图（黄色卡通怪兽）
└── Saomale/
    ├── SaomaleApp.swift         # App 入口 + 三页签
    ├── Models.swift             # 题库/题目/档位模型 + 示例题库
    ├── Store.swift              # JSON 本地持久化
    ├── Parser.swift             # PDF/docx/TXT 解析 + 切题 + 最小 ZIP 读取
    ├── Views/
    │   ├── GlassStyle.swift     # 液态玻璃样式 + 星星点选
    │   ├── HomeView.swift       # 首页刷题卡片
    │   ├── BankListView.swift   # 题库切换/改名/删除
    │   ├── ImportView.swift     # 导入 + 预览（删题/合并）
    │   └── MineView.swift       # 我的：四档卡片/设置/复习
    └── Assets.xcassets/         # AppIcon
```

## 已知取舍

- 液态玻璃用 `ultraThinMaterial` + 高光描边模拟，不用 iOS 26 的 `glassEffect` API，保证 CI 的 Xcode 版本和 iOS 17 都能编译运行。
- 切题是规则识别：阿拉伯题号做顺序校验（顺延或从 1 重开才切），减少把解析里小编号误切成题；格式特别乱的文档请在预览页删题/合并修正。
- docx 只提取正文文本，图片、公式对象不保留。

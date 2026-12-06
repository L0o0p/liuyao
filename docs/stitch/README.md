# Google Stitch 界面提示词

按「今日 / 章节 / 我的」这套导航，每个界面一份提示词，用来在 Google Stitch 里生成设计稿。

## 使用顺序

1. 新建一个 Stitch 项目，先发 [00-design-system.md](00-design-system.md) 里的全局说明（支持 DESIGN.md 时直接作为 DESIGN.md）。
2. 生成 [01-today.md](01-today.md)，反复调整到满意，用它定下颜色、字体和卡片样式。
3. 按编号依次生成其余界面。每段提示词开头已经写了「沿用本项目已有的设计风格和组件」，不要删。
4. 一个界面一次对话；同一界面的不同状态（如答对 / 答错）在该界面基础上生成变体。

## 文件

| 文件 | 界面 |
|---|---|
| [00-design-system.md](00-design-system.md) | 全局设计说明 |
| [01-today.md](01-today.md) | 今日（含已学完状态） |
| [02-practice-teaching.md](02-practice-teaching.md) | 练习：教学卡 |
| [03-practice-question.md](03-practice-question.md) | 练习：答题 |
| [04-practice-feedback.md](04-practice-feedback.md) | 练习：答对 / 答错 |
| [05-practice-dialogs.md](05-practice-dialogs.md) | 练习：本次练完了 / 休息一下 |
| [06-chapters.md](06-chapters.md) | 章节列表 |
| [07-chapter-detail.md](07-chapter-detail.md) | 章节详情 |
| [08-lookup.md](08-lookup.md) | 做题时查表 |
| [09-mine.md](09-mine.md) | 我的 |
| [10-group-intro.md](10-group-intro.md) | 新小组引入（已定方向，未开发） |
| [11-changsheng-steps.md](11-changsheng-steps.md) | 十二长生分步讲解（已定方向，未开发） |

## 调整技巧

- 一次只改一件事，例如「把选项按钮加高，文字能放两行」。
- 风格跑偏时：「按「今日」页的颜色、字体和卡片样式重做这一屏」。
- 只有 Rapid 模式能导出到 Figma；Pro 模式效果更好但只能导出 HTML/CSS。最终用 Flutter 重写，导出稿用来对照即可。
- 示例数据都取自 App 里的真实内容，改提示词时也请用真实内容，避免出现英文占位文字。

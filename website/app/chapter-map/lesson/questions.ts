// 演示用的写死题目：地支 · 月份时辰（地图上当前那一课）。
// 数据和 App 的 lib/data/di_zhi.dart 一致：月份用「正月」「十一月」，时段用「23-1」。

export type Question = {
  id: string;
  /** 题干上方的小标签，对应 App 的题型名。 */
  kind: "地支月份" | "地支时辰";
  prompt: string;
  options: string[];
  answer: string;
  /** 答错时在反馈条里补一句为什么。 */
  explain: string;
};

export const lessonQuestions: Question[] = [
  {
    id: "yin-month",
    kind: "地支月份",
    prompt: "「寅」是农历几月？",
    options: ["十一月", "正月", "七月", "二月"],
    answer: "正月",
    explain: "寅月是正月，一年从寅月开始。",
  },
  {
    id: "wu-hour",
    kind: "地支时辰",
    prompt: "「午时」是几点到几点？",
    options: ["9-11", "13-15", "11-13", "23-1"],
    answer: "11-13",
    explain: "子时从 23 点起，每个时辰两小时，午时是 11-13。",
  },
  {
    id: "month-8",
    kind: "地支月份",
    prompt: "农历八月是哪个地支？",
    options: ["申", "酉", "戌", "卯"],
    answer: "酉",
    explain: "寅正月往后数七位：卯二、辰三、巳四、午五、未六、申七、酉八。",
  },
];

/** 首次就答对的题全对时额外奖励。 */
export const BASE_XP = 10;
export const PERFECT_BONUS_XP = 5;

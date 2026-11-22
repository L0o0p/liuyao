// 爻爻爻 demo 页面共用的界面基础件。颜色全部来自 ./tokens.css 的 Tailwind 类。

import type { ReactNode } from "react";

/** 立体按钮的配色。面色 / 描边 / 投影 / 文字一起定，组件里只挑名字。 */
const tactileTones = {
  /** 关卡地图的主行动：开始闯关、打开宝箱 */
  orange: "bg-map-orange border-map-orange-edge text-white tactile-edge-map-orange-deep",
  /** 当前关卡节点 */
  gold: "bg-map-gold border-white text-white tactile-edge-map-gold-edge",
  /** 完成页的领取按钮 */
  honey: "bg-tertiary-fixed-dim border-transparent text-on-tertiary-fixed tactile-edge-tertiary-edge",
  /** 已完成 / 复习 */
  matcha: "bg-secondary-container border-secondary text-secondary tactile-edge-secondary",
  /** 白底次要按钮 */
  paper: "bg-white border-outline-variant text-primary tactile-edge-outline-variant",
  locked: "bg-map-locked border-white/60 text-outline tactile-edge-map-locked-edge",
  /** 做题页 */
  correct: "bg-feedback-correct border-transparent text-white tactile-edge-feedback-correct-edge",
  wrong: "bg-feedback-wrong border-transparent text-white tactile-edge-feedback-wrong-edge",
  select: "bg-feedback-select border-transparent text-white tactile-edge-feedback-select-edge",
  disabled: "bg-quiz-border border-transparent text-quiz-muted",
} as const;

export type TactileTone = keyof typeof tactileTones;

const depths = {
  0: "tactile-depth-0",
  3: "tactile-depth-3",
  4: "tactile-depth-4",
  5: "tactile-depth-5",
  6: "tactile-depth-6",
  7: "tactile-depth-7",
} as const;

/**
 * 立体按钮的类名，按钮和 Link 都能用。
 * 例：<Link className={tactile("orange", 5, "rounded-2xl border-2 py-3")}>
 */
export function tactile(tone: TactileTone, depth: keyof typeof depths = 4, extra = "") {
  // 禁用色按钮是平的，没有厚度。
  const d = tone === "disabled" ? 0 : depth;
  return `tactile ${depths[d]} ${tactileTones[tone]} ${extra}`.trim();
}

/** 卡片：白底饼干投影（成绩卡、对照表卡） */
export const biscuitCard = "rounded-2xl bg-white shadow-biscuit";
/**
 * 卡片：棕色描边 + 棕色投影（弹出卡、提示条）。muted 用于未解锁内容，描边换成饼干色。
 * 颜色由参数决定，不要在外面再追加 border-* / shadow-* 覆盖：Tailwind 同类冲突时谁生效看 CSS 顺序，不看 className 顺序。
 */
export function inkCard(muted = false) {
  return `rounded-3xl border-2 bg-white shadow-edge-md ${
    muted ? "border-outline-variant shadow-outline-variant" : "border-primary-container shadow-primary-container"
  }`;
}

const chipTones = {
  ink: "bg-primary-container text-white",
  matcha: "bg-secondary text-white",
  peach: "bg-primary-fixed text-primary border border-primary-container/20",
  honey: "bg-tertiary-fixed text-on-tertiary-fixed",
  mint: "bg-secondary-fixed text-on-secondary-fixed",
  apricot: "bg-primary-fixed text-on-primary-fixed-variant",
  muted: "bg-surface-container text-on-surface-variant",
  locked: "bg-outline/20 text-outline",
} as const;

export type ChipTone = keyof typeof chipTones;

const chipSizes = {
  sm: "px-2 text-[11px] font-bold",
  md: "px-2.5 text-[12px] font-extrabold",
} as const;

/** 小标签：状态、课次、成绩评价 */
export function Chip({
  tone,
  size = "sm",
  children,
}: {
  tone: ChipTone;
  size?: keyof typeof chipSizes;
  children: ReactNode;
}) {
  return (
    <span
      className={`inline-flex items-center gap-1 whitespace-nowrap rounded-full py-0.5 leading-tight ${chipSizes[size]} ${chipTones[tone]}`}
    >
      {children}
    </span>
  );
}

/** 对话气泡下面的小三角：外层描边色，内层填充色，两个三角叠出描边效果。 */
export function BubbleTail({ side = "bottom" }: { side?: "bottom" | "left" }) {
  if (side === "left") {
    return (
      <span className="absolute -left-[9px] bottom-4 h-4 w-4 rotate-45 border-b-2 border-l-2 border-quiz-border bg-white" />
    );
  }
  return (
    <>
      <span className="absolute -bottom-[7px] left-1/2 -ml-[6px] h-0 w-0 border-x-[6px] border-t-[7px] border-x-transparent border-t-primary-container" />
      <span className="absolute -bottom-[4px] left-1/2 -ml-[5px] h-0 w-0 border-x-[5px] border-t-[6px] border-x-transparent border-t-white" />
    </>
  );
}

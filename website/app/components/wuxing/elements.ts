// 五行的名字和配色。颜色类名来自 app/design/tokens.css 的 wuxing-*。

export type WuXing = "wood" | "fire" | "earth" | "metal" | "water";

/** 相生顺序：木 → 火 → 土 → 金 → 水 → 木 */
export const wuXingOrder: WuXing[] = ["wood", "fire", "earth", "metal", "water"];

export const wuXingInfo: Record<WuXing, { name: string; face: string; char: string }> = {
  wood: { name: "木", face: "fill-wuxing-wood", char: "fill-wuxing-cream" },
  fire: { name: "火", face: "fill-wuxing-fire", char: "fill-wuxing-cream" },
  earth: { name: "土", face: "fill-wuxing-earth", char: "fill-wuxing-ink" },
  metal: { name: "金", face: "fill-wuxing-metal", char: "fill-wuxing-ink" },
  water: { name: "水", face: "fill-wuxing-water", char: "fill-wuxing-cream" },
};

export const wuXingFont = '"PingFang SC", "Hiragino Sans GB", "Noto Sans SC", "Microsoft YaHei", sans-serif';

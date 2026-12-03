// 五行图标本体，不带圆底。镂空部分用的是对应五行的底色，所以要放在同色底上用（见 WuXingBadge）。

import type { ReactNode, SVGProps } from "react";
import { wuXingInfo, type WuXing } from "./elements";

type Strokes = { line: number; detail: number };

/** 路径画在 100×100 的网格里，以 (50, 50) 为中心。 */
const paths: Record<WuXing, (s: Strokes) => ReactNode> = {
  wood: ({ line, detail }) => (
    <>
      <g fill="none" strokeLinecap="round" strokeLinejoin="round" className="stroke-wuxing-cream">
        <path strokeWidth={line} d="M46 86C44.4 74 45.8 64 51 57" />
        <path strokeWidth={line} d="M43 55.6C26.2 59.8 10.8 47.2 10.8 23.4C31.8 22 43 34.6 43 55.6Z" />
        <path strokeWidth={detail} d="M37 48.5L21.5 33.5" />
      </g>
      <path className="fill-wuxing-cream" d="M50 58.4C48.6 36 64 17.8 89.2 15C90.6 40.2 75.2 58.4 50 58.4Z" />
      <path
        fill="none"
        strokeWidth={detail}
        strokeLinecap="round"
        className="stroke-wuxing-wood"
        d="M56.5 51.5Q66.5 41.5 79.5 26.5"
      />
    </>
  ),
  fire: () => (
    <>
      <path
        className="fill-wuxing-cream"
        d="M47.7 92.1C27.4 92.1 16.4 78.1 17.9 60.9C19.5 46.9 28.9 40.6 30.5 28.2C36.7 36 38.3 42.2 36.7 48.4C41.4 34.4 50.8 23.5 52.3 7.9C64.8 20.4 71.1 31.3 67.9 45.3C71.1 40.6 74.2 37.5 75.7 32.8C82 45.3 80.4 57.8 77.3 65.6C74.2 81.2 61.7 92.1 47.7 92.1Z"
      />
      <path
        className="fill-wuxing-fire"
        d="M47.7 85.1C35.2 85.1 29 75.7 30.5 65.6C32.1 56.2 38.3 51.6 41.4 40.6C46.1 48.4 50.8 53.1 52.3 60.1C55.5 56.2 57 53.1 57 47.7C64.8 57 66.4 67.2 63.3 75C60.1 82 55.5 85.1 47.7 85.1Z"
      />
      <path
        className="fill-wuxing-cream"
        d="M47.7 82C41.4 82 38.3 77.3 39.9 71.1C41.4 66.4 45.3 63.3 46.9 57C50 63.3 54.7 67.9 54.7 74.2C54.7 78.9 51.6 82 47.7 82Z"
      />
    </>
  ),
  earth: ({ detail }) => (
    <>
      <path
        strokeWidth={detail}
        strokeLinejoin="round"
        className="fill-wuxing-cream stroke-wuxing-cream"
        d="M8 80L29 48L37.5 57L52 18L63 35L71 27L92 80Z"
      />
      <path className="fill-wuxing-earth-deep" d="M52 23L46.5 37L50 33.5L53.5 38L57 32L60 35Z" />
    </>
  ),
  metal: ({ detail }) => (
    <>
      <circle cx="50" cy="50" r="39" className="fill-wuxing-ink" />
      <circle cx="50" cy="50" r="30" fill="none" strokeWidth={detail} className="stroke-wuxing-metal" />
      <rect x="38" y="38" width="24" height="24" rx="3" className="fill-wuxing-metal" />
    </>
  ),
  water: ({ line }) => (
    <>
      <path
        className="fill-wuxing-cream"
        d="M5.8 58.5C20.1 52 30.5 41.6 38.3 32.5C47.4 22.1 61.7 16.9 74.7 22.1C86.4 27.3 89 40.3 81.2 45.5C76 49.4 69.5 45.5 70.8 40.3C63 39 55.2 44.2 53.9 52C52.6 55.9 55.2 58.5 59.1 58.5Z"
      />
      <g fill="none" strokeWidth={line} strokeLinecap="round" className="stroke-wuxing-cream">
        <path d="M7.1 68.9C14.9 63.7 22.7 63.7 30.5 68.9S46.1 74.1 53.9 68.9S69.5 63.7 77.3 68.9S87.7 72.8 91.6 70.2" />
        <path d="M12.3 80.6C20.1 75.4 27.9 75.4 35.7 80.6S51.3 85.8 59.1 80.6S74.7 75.4 82.5 80.6" />
      </g>
    </>
  ),
};

/**
 * 每个图标绕中心的缩放，让它们在 100 的格子里看起来一样大（比例照原稿）：
 * 宽的图形（土宽 92、水宽 88）撑满，高的火只到 74，木约 82×72，圆形的金直径 66。
 * 缩放后线宽仍然统一：主线条 6、细节线 4。
 */
const fit: Record<WuXing, number> = { wood: 0.94, fire: 0.88, earth: 1.04, metal: 0.85, water: 1 };

type GlyphProps = Omit<SVGProps<SVGSVGElement>, "children"> & { element: WuXing; size?: number | string };

/** 单独的五行图标。也可以嵌在别的 SVG 里，用 x / y / width / height 定位。 */
export function WuXingGlyph({ element, size = 48, ...rest }: GlyphProps) {
  const k = fit[element];
  return (
    <svg width={size} height={size} viewBox="0 0 100 100" role="img" aria-label={wuXingInfo[element].name} {...rest}>
      <g transform={`translate(50 50) scale(${k}) translate(-50 -50)`}>{paths[element]({ line: 6 / k, detail: 4 / k })}</g>
    </svg>
  );
}

import type { SVGProps } from "react";
import { wuXingFont, wuXingInfo, type WuXing } from "./elements";
import { WuXingGlyph } from "./glyph";

/**
 * 圆内「图标 + 字」作为一组垂直居中：图标最高 106（火），间距 16，字高 56，整组 178，
 * 离内圈上下各留约 18。图标格子 144，宽的图形（土、水）占圆直径的 60% 左右。
 */
const glyphBox = 144;
const iconHeight = 106;
const gap = 16;
const charSize = 60;
const groupTop = -(iconHeight + gap + 56) / 2;
const iconCenter = groupTop + iconHeight / 2;
const charCenter = groupTop + iconHeight + gap + 28;

/** 圆章画在以 (0, 0) 为圆心、半径 112 的坐标里，给 WuXingCycle 直接摆位置用。 */
export function BadgeShape({ element }: { element: WuXing }) {
  const { name, face, char } = wuXingInfo[element];
  return (
    <g>
      <circle cx="5" cy="8" r="112" className="fill-wuxing-shadow" />
      <circle r="112" strokeWidth="9" className={`${face} stroke-wuxing-ink`} />
      <WuXingGlyph
        element={element}
        x={-glyphBox / 2}
        y={iconCenter - glyphBox / 2}
        width={glyphBox}
        height={glyphBox}
        aria-hidden
      />
      <text
        y={charCenter}
        textAnchor="middle"
        dominantBaseline="central"
        fontSize={charSize}
        fontWeight="700"
        fontFamily={wuXingFont}
        className={char}
      >
        {name}
      </text>
    </g>
  );
}

type BadgeProps = Omit<SVGProps<SVGSVGElement>, "children"> & { element: WuXing; size?: number | string };

/** 五行圆章：彩色圆底 + 图标 + 汉字。 */
export function WuXingBadge({ element, size = 120, ...rest }: BadgeProps) {
  return (
    <svg width={size} height={size} viewBox="-125 -125 250 250" role="img" aria-label={wuXingInfo[element].name} {...rest}>
      <BadgeShape element={element} />
    </svg>
  );
}

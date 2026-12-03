import type { SVGProps } from "react";
import { BadgeShape } from "./badge";
import { wuXingFont, type WuXing } from "./elements";

export type WuXingRelation = "sheng" | "ke";

const center = { x: 512, y: 535 };
const nodeRadius = 345;
const badgeRadius = 112;
/** 五个圆章的位置，从火开始顺时针，角度以正右为 0°。 */
const nodes: Record<WuXing, number> = { fire: -90, earth: -18, metal: 54, water: 126, wood: 198 };
const sheng: [WuXing, WuXing][] = [
  ["wood", "fire"],
  ["fire", "earth"],
  ["earth", "metal"],
  ["metal", "water"],
  ["water", "wood"],
];
const ke: [WuXing, WuXing][] = [
  ["wood", "earth"],
  ["earth", "water"],
  ["water", "fire"],
  ["fire", "metal"],
  ["metal", "wood"],
];

function point(r: number, deg: number) {
  const rad = (deg * Math.PI) / 180;
  return { x: center.x + r * Math.cos(rad), y: center.y + r * Math.sin(rad) };
}

const fmt = ({ x, y }: { x: number; y: number }) => `${x.toFixed(1)} ${y.toFixed(1)}`;

/**
 * 相生：沿外圈顺时针的弧形粗箭头。箭身是一段圆环，箭头是三角形，合成一条闭合路径好统一描边。
 * 箭尾从起点圆章底下伸出来（偏 11°），被圆章盖住。
 */
function arcArrow(from: WuXing, to: WuXing) {
  const R = 392;
  const shaft = 22;
  const head = 48;
  const start = nodes[from] + 11;
  let tip = nodes[to] - 20;
  if (tip < start) tip += 360;
  const base = tip - 11;
  const outer = R + shaft;
  const inner = R - shaft;
  return [
    `M${fmt(point(outer, start))}`,
    `A${outer} ${outer} 0 0 1 ${fmt(point(outer, base))}`,
    `L${fmt(point(R + head, base))}`,
    `L${fmt(point(R, tip))}`,
    `L${fmt(point(R - head, base))}`,
    `L${fmt(point(inner, base))}`,
    `A${inner} ${inner} 0 0 0 ${fmt(point(inner, start))}`,
    "Z",
  ].join("");
}

/** 相克：两个圆章之间的直箭头，箭尾藏在起点圆章底下，箭尖停在终点圆章描边外。 */
function lineArrow(from: WuXing, to: WuXing) {
  const a = point(nodeRadius, nodes[from]);
  const b = point(nodeRadius, nodes[to]);
  const len = Math.hypot(b.x - a.x, b.y - a.y);
  const u = { x: (b.x - a.x) / len, y: (b.y - a.y) / len };
  const n = { x: -u.y, y: u.x };
  const shaft = 13;
  const head = 34;
  const headLength = 58;
  const at = (along: number, side: number) => ({
    x: a.x + u.x * along + n.x * side,
    y: a.y + u.y * along + n.y * side,
  });
  const tail = badgeRadius - 40;
  const tip = len - badgeRadius - 10;
  const base = tip - headLength;
  return [
    `M${fmt(at(tail, shaft))}`,
    `L${fmt(at(base, shaft))}`,
    `L${fmt(at(base, head))}`,
    `L${fmt(at(tip, 0))}`,
    `L${fmt(at(base, -head))}`,
    `L${fmt(at(base, -shaft))}`,
    `L${fmt(at(tail, -shaft))}`,
    "Z",
  ].join("");
}

const variants = {
  sheng: {
    label: "相生",
    aria: "五行相生：木生火，火生土，土生金，金生水，水生木",
    arrows: sheng.map(([from, to]) => arcArrow(from, to)),
    arrowFill: "fill-wuxing-arrow",
    ring: "stroke-wuxing-ring",
  },
  ke: {
    label: "相克",
    aria: "五行相克：木克土，土克水，水克火，火克金，金克木",
    arrows: ke.map(([from, to]) => lineArrow(from, to)),
    arrowFill: "fill-wuxing-ke",
    ring: "stroke-wuxing-ke",
  },
} as const;

type DiagramProps = Omit<SVGProps<SVGSVGElement>, "children"> & {
  relation: WuXingRelation;
  size?: number | string;
};

/** 五行相生 / 相克图，画布 1024×1024。 */
export function WuXingDiagram({ relation, size = "100%", ...rest }: DiagramProps) {
  const v = variants[relation];
  return (
    <svg width={size} height={size} viewBox="0 0 1024 1024" role="img" aria-label={v.aria} {...rest}>
      <rect width="1024" height="1024" className="fill-wuxing-paper" />

      <g strokeWidth="6" strokeLinejoin="round" className={`${v.arrowFill} stroke-wuxing-ink`}>
        {v.arrows.map((d) => (
          <path key={d} d={d} />
        ))}
      </g>

      {(Object.keys(nodes) as WuXing[]).map((element) => (
        <g key={element} transform={`translate(${fmt(point(nodeRadius, nodes[element]))})`}>
          <BadgeShape element={element} />
        </g>
      ))}

      <rect x="386" y="448" width="252" height="128" rx="64" strokeWidth="5" className={`fill-wuxing-paper ${v.ring}`} />
      <text
        x="512"
        y="514"
        textAnchor="middle"
        dominantBaseline="central"
        fontSize="78"
        fontWeight="700"
        fontFamily={wuXingFont}
        className="fill-wuxing-ink"
      >
        {v.label}
      </text>
    </svg>
  );
}

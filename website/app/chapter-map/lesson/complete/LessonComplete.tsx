"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useState, type CSSProperties, type ReactNode } from "react";
import { CoinnyFileProvider, CoinnyRive } from "../../CoinnyRive";
import { chapters, progress } from "../../data";
import {
  ArrowRightIcon,
  BoltIcon,
  CheckIcon,
  FlameIcon,
  ReviewIcon,
  StarIcon,
  TargetIcon,
  TimerIcon,
} from "../../icons";
import styles from "../lesson.module.css";

const chapter = chapters[progress.chapterIndex];
const lesson = chapter.nodes[progress.nodeIndex];

/** App 的奶油 / 抹茶 / 饼干色板，和 docs/ui/*.html 用的是同一套。 */
const c = {
  surface: "#FDF9EE",
  card: "#FFFFFF",
  cardEdge: "#D6C3B8",
  primary: "#603718",
  onVariant: "#51443C",
  secondary: "#4B6548",
  secondaryFixed: "#CDEBC5",
  secondaryFixedDim: "#B1CFAB",
  onSecondaryFixed: "#082009",
  tertiaryFixed: "#FFDF9B",
  tertiaryFixedDim: "#F1C042",
  tertiaryContainer: "#705400",
  onTertiaryFixed: "#251A00",
  primaryFixed: "#FFDCC6",
  primaryFixedDim: "#F6BA91",
  onPrimaryFixedVariant: "#663D1D",
  errorContainer: "#FFDAD6",
  platform: "#ECE8DD",
};

type Piece = {
  /** 落点相对 Coinny 中心的偏移（px）。 */
  x: number;
  y: number;
  shape: "dot" | "pill" | "chip";
  w: number;
  h: number;
  color: string;
  rot: number;
  opacity?: number;
};

// 一圈彩片均匀散在 Coinny 四周，中间留空给角色。位置写死，服务端和客户端渲染一致。
const pieces: Piece[] = [
  { x: -150, y: -140, shape: "dot", w: 12, h: 12, color: c.tertiaryFixedDim, rot: 0 },
  { x: -82, y: -158, shape: "pill", w: 16, h: 7, color: c.secondaryFixed, rot: 20 },
  { x: 36, y: -162, shape: "dot", w: 7, h: 7, color: c.secondaryFixedDim, rot: 0 },
  { x: 108, y: -150, shape: "chip", w: 9, h: 14, color: c.primaryFixed, rot: 40 },
  { x: 168, y: -104, shape: "dot", w: 10, h: 10, color: c.errorContainer, rot: 0 },
  { x: -182, y: -66, shape: "chip", w: 8, h: 14, color: c.tertiaryFixed, rot: -30 },
  { x: 178, y: -24, shape: "pill", w: 18, h: 8, color: c.primaryFixedDim, rot: 35, opacity: 0.8 },
  { x: -158, y: 26, shape: "pill", w: 16, h: 7, color: c.secondary, rot: 15, opacity: 0.35 },
  { x: 152, y: 64, shape: "dot", w: 9, h: 9, color: c.tertiaryFixedDim, rot: 0 },
  { x: -178, y: 112, shape: "dot", w: 8, h: 8, color: c.primaryFixedDim, rot: 0 },
  { x: -104, y: 150, shape: "chip", w: 10, h: 10, color: c.tertiaryFixed, rot: 45 },
  { x: -34, y: 172, shape: "pill", w: 14, h: 6, color: c.errorContainer, rot: -10 },
  { x: 118, y: 140, shape: "pill", w: 16, h: 8, color: c.secondaryFixedDim, rot: -20 },
  { x: 180, y: 150, shape: "chip", w: 8, h: 13, color: c.primaryFixed, rot: 25 },
];

export default function LessonComplete({
  xp,
  accuracy,
  seconds,
  fixed,
  total,
}: {
  xp: number;
  accuracy: number;
  seconds: number;
  fixed: number;
  total: number;
}) {
  const router = useRouter();
  const [claimed, setClaimed] = useState(false);
  const perfect = fixed === 0;

  const xpShown = useCountUp(xp, 900, 1000);
  const accShown = useCountUp(accuracy, 900, 1150);
  const secShown = useCountUp(seconds, 900, 1300);

  useEffect(() => {
    if (!claimed) return;
    // 先让按钮变成「已领取」停一下，再回地图。
    const t = window.setTimeout(() => router.push("/chapter-map"), 650);
    return () => window.clearTimeout(t);
  }, [claimed, router]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Enter") setClaimed(true);
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  return (
    <CoinnyFileProvider>
      <div
        className="relative flex min-h-[100dvh] select-none flex-col overflow-hidden"
        style={{ backgroundColor: c.surface, color: c.primary }}
      >
        <div className="mx-auto flex w-full max-w-[480px] flex-1 flex-col px-5 pt-[max(20px,env(safe-area-inset-top))]">
          {/* 角色、标题和成绩卡作为一组，在按钮上方的空间里垂直居中 */}
          <div className="flex flex-1 flex-col justify-center">
            <Hero lessonTitle={`${chapter.title} · ${lesson.title}`} />

            <div className="mt-1 text-center">
              <h1
                className={`${styles.title} text-[30px] font-extrabold leading-tight tracking-tight`}
                style={{ animationDelay: "550ms" }}
              >
                {perfect ? "完美通关！" : "课程完成！"}
              </h1>
              <p
                className={`${styles.rise} mx-auto mt-1.5 max-w-[300px] text-[15px] font-semibold leading-relaxed`}
                style={{ color: c.onVariant, animationDelay: "700ms" }}
              >
                {perfect
                  ? `${total} 道题全部一次答对，${lesson.title}记得很牢。`
                  : `你改正了 ${fixed} 道错题，下次见到它们就不怕了。`}
              </p>
            </div>

            <div className="mt-6 grid grid-cols-3 gap-2.5">
              <StatCard
                delay={900}
                icon={<BoltIcon size={16} />}
                iconColor={c.tertiaryContainer}
                label="经验"
                value={`+${xpShown}`}
                valueColor={c.primary}
                chip={perfect ? "含满分 +5" : "完成本课"}
                chipBg={c.tertiaryFixed}
                chipText={c.onTertiaryFixed}
              />
              <StatCard
                delay={1050}
                icon={<TargetIcon size={16} />}
                iconColor={c.secondary}
                label="正确率"
                value={`${accShown}%`}
                valueColor={c.secondary}
                chip={accuracyChip(accuracy)}
                chipBg={c.secondaryFixed}
                chipText={c.onSecondaryFixed}
              />
              <StatCard
                delay={1200}
                icon={<TimerIcon size={16} />}
                iconColor={c.primary}
                label="用时"
                value={formatTime(secShown)}
                valueColor={c.primary}
                chip={speedChip(seconds / total)}
                chipBg={c.primaryFixed}
                chipText={c.onPrimaryFixedVariant}
              />
            </div>

          </div>

          <div
            className={`${styles.rise} flex flex-col gap-2 pb-[max(20px,env(safe-area-inset-bottom))] pt-6`}
            style={{ animationDelay: "1400ms" }}
          >
            <button
              type="button"
              autoFocus
              disabled={claimed}
              onClick={() => setClaimed(true)}
              className={`${styles.tactile} flex w-full items-center justify-center gap-2 rounded-full py-4 text-[17px] font-extrabold`}
              style={
                {
                  "--face": c.tertiaryFixedDim,
                  "--edge": "#9A7000",
                  color: c.onTertiaryFixed,
                } as CSSProperties
              }
            >
              {claimed ? (
                <>
                  <CheckIcon size={20} />
                  已领取 +{xp} 经验
                </>
              ) : (
                <>
                  领取 {xp} 经验
                  <ArrowRightIcon size={20} />
                </>
              )}
            </button>
            {/* 有错题时才给「再练一遍」，全对时不打扰。 */}
            {!perfect && (
              <Link
                href="/chapter-map/lesson"
                replace
                className="flex items-center justify-center gap-1 rounded-full py-2.5 text-[14px] font-bold transition-colors hover:text-[#603718] active:scale-95"
                style={{ color: c.onVariant }}
              >
                <ReviewIcon size={17} />
                再练一遍这一课
              </Link>
            )}
          </div>
        </div>
      </div>
    </CoinnyFileProvider>
  );
}

function Hero({ lessonTitle }: { lessonTitle: string }) {
  return (
    <section className="relative flex flex-col items-center pt-2">
      {/* 彩片层 */}
      <div aria-hidden="true" className="pointer-events-none absolute inset-x-[-20px] inset-y-0">
        {pieces.map((p, i) => (
          <span
            key={i}
            className={styles.burst}
            style={{ "--x": `${p.x}px`, "--y": `${p.y}px`, "--delay": `${150 + (i % 5) * 40}ms` } as CSSProperties}
          >
            <span
              className={`${styles.drift} block`}
              style={
                {
                  width: p.w,
                  height: p.h,
                  marginLeft: -p.w / 2,
                  marginTop: -p.h / 2,
                  backgroundColor: p.color,
                  opacity: p.opacity ?? 0.9,
                  borderRadius: p.shape === "dot" ? "50%" : p.shape === "pill" ? 999 : 3,
                  "--rot": `${p.rot}deg`,
                  "--dur": `${3.4 + (i % 4) * 0.55}s`,
                  "--delay": `${(i % 6) * 180}ms`,
                  "--float": `${i % 2 ? -9 : -6}px`,
                  "--sway": `${i % 3 ? 16 : -12}deg`,
                } as CSSProperties
              }
            />
          </span>
        ))}
      </div>

      {/* 本课完成的小药丸，弹进来后有一道光扫过 */}
      <div
        className={`${styles.pillIn} relative z-10 flex items-center gap-1.5 overflow-hidden rounded-full px-4 py-1.5 text-[13px] font-bold tracking-wide`}
        style={{
          backgroundColor: c.tertiaryFixed,
          color: c.onTertiaryFixed,
          boxShadow: "0 3px 0 rgba(112,84,0,0.25)",
        }}
      >
        <span style={{ color: c.tertiaryContainer }}>
          <StarIcon size={15} />
        </span>
        {lessonTitle} 已完成
        <span className={styles.shimmer} aria-hidden="true" />
      </div>

      {/* Coinny 舞台：光晕 + 底座 + 两侧小徽章 */}
      <div className="relative mt-3 flex h-[220px] w-[220px] items-center justify-center">
        <div
          aria-hidden="true"
          className={`${styles.glow} absolute h-60 w-60 rounded-full blur-2xl`}
          style={{
            background: `linear-gradient(to top right, ${c.secondaryFixed}66, ${c.tertiaryFixed}4D, ${c.primaryFixed}33)`,
          }}
        />
        <div
          aria-hidden="true"
          className="absolute bottom-2 h-7 w-36 rounded-full blur-[2px]"
          style={{ backgroundColor: `${c.platform}CC` }}
        />
        <div className={`${styles.hero} relative`} style={{ filter: "drop-shadow(0 10px 16px rgba(96,55,24,0.18))" }}>
          <CoinnyRive size={200} autoReplay />
        </div>
        <Badge className="-right-1 top-1" delay={950} size={30}>
          <span style={{ color: c.tertiaryFixedDim }}>
            <StarIcon size={18} />
          </span>
        </Badge>
        <Badge className="-left-2 top-14" delay={1100} size={26}>
          <span style={{ color: c.secondary }}>
            <FlameIcon size={15} />
          </span>
        </Badge>
      </div>
    </section>
  );
}

function Badge({
  className,
  delay,
  size,
  children,
}: {
  className: string;
  delay: number;
  size: number;
  children: ReactNode;
}) {
  return (
    <div
      aria-hidden="true"
      className={`${styles.badgeIn} absolute z-10 ${className}`}
      style={{ "--delay": `${delay}ms` } as CSSProperties}
    >
      <div
        className={`${styles.bob} flex items-center justify-center rounded-full bg-white`}
        style={
          {
            width: size,
            height: size,
            boxShadow: "0 3px 0 rgba(123,78,45,0.15)",
            "--delay": `${delay}ms`,
          } as CSSProperties
        }
      >
        {children}
      </div>
    </div>
  );
}

function StatCard({
  delay,
  icon,
  iconColor,
  label,
  value,
  valueColor,
  chip,
  chipBg,
  chipText,
}: {
  delay: number;
  icon: ReactNode;
  iconColor: string;
  label: string;
  value: string;
  valueColor: string;
  chip: string;
  chipBg: string;
  chipText: string;
}) {
  return (
    <div
      className={`${styles.rise} flex flex-col items-center rounded-2xl px-1.5 py-3`}
      style={{
        backgroundColor: c.card,
        boxShadow: `0 4px 0 ${c.cardEdge}, 0 8px 16px rgba(96,55,24,0.06)`,
        animationDelay: `${delay}ms`,
      }}
    >
      <div className="flex items-center gap-1 text-[12px] font-bold" style={{ color: c.onVariant }}>
        <span style={{ color: iconColor }}>{icon}</span>
        {label}
      </div>
      <p className="my-1.5 text-[22px] font-extrabold leading-tight tabular-nums" style={{ color: valueColor }}>
        {value}
      </p>
      <span
        className="whitespace-nowrap rounded-full px-2 py-0.5 text-[11px] font-bold leading-tight"
        style={{ backgroundColor: chipBg, color: chipText }}
      >
        {chip}
      </span>
    </div>
  );
}

function accuracyChip(acc: number) {
  if (acc === 100) return "一次全对";
  if (acc >= 80) return "状态不错";
  if (acc >= 50) return "还要再练";
  return "多看几遍表";
}

function speedChip(secondsPerQuestion: number) {
  if (secondsPerQuestion <= 10) return "反应很快";
  if (secondsPerQuestion <= 20) return "节奏稳定";
  return "慢慢来也行";
}

function formatTime(total: number) {
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${m}:${String(s).padStart(2, "0")}`;
}

/** 数字从 0 滚到目标值；减少动态效果时直接显示结果。 */
function useCountUp(target: number, duration: number, delay: number) {
  const [value, setValue] = useState(0);
  useEffect(() => {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
      const id = requestAnimationFrame(() => setValue(target));
      return () => cancelAnimationFrame(id);
    }
    let frame = 0;
    const start = performance.now() + delay;
    const step = (now: number) => {
      const t = Math.min(1, Math.max(0, (now - start) / duration));
      setValue(Math.round(target * (1 - Math.pow(1 - t, 3))));
      if (t < 1) frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(frame);
  }, [target, duration, delay]);
  return value;
}

"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useState, type CSSProperties, type ReactNode } from "react";
import { biscuitCard, Chip, tactile, type ChipTone } from "../../../design/ui";
import { CoinnyFileProvider, CoinnyRive } from "../../CoinnyRive";
import { chapters, progress } from "../../data";
import {
  ArrowRightIcon,
  CheckIcon,
  CoinIcon,
  FlameIcon,
  ReviewIcon,
  StarIcon,
  TargetIcon,
  TimerIcon,
} from "../../icons";
import styles from "../lesson.module.css";

const chapter = chapters[progress.chapterIndex];
const lesson = chapter.nodes[progress.nodeIndex];

type Piece = {
  /** 落点相对 Coinny 中心的偏移（px）。 */
  x: number;
  y: number;
  shape: "dot" | "pill" | "chip";
  w: number;
  h: number;
  /** 背景色类名，来自 tokens.css */
  color: string;
  rot: number;
  opacity?: number;
};

// 一圈彩片均匀散在 Coinny 四周，中间留空给角色。位置写死，服务端和客户端渲染一致。
const pieces: Piece[] = [
  { x: -150, y: -140, shape: "dot", w: 12, h: 12, color: "bg-tertiary-fixed-dim", rot: 0 },
  { x: -82, y: -158, shape: "pill", w: 16, h: 7, color: "bg-secondary-fixed", rot: 20 },
  { x: 36, y: -162, shape: "dot", w: 7, h: 7, color: "bg-secondary-fixed-dim", rot: 0 },
  { x: 108, y: -150, shape: "chip", w: 9, h: 14, color: "bg-primary-fixed", rot: 40 },
  { x: 168, y: -104, shape: "dot", w: 10, h: 10, color: "bg-error-container", rot: 0 },
  { x: -182, y: -66, shape: "chip", w: 8, h: 14, color: "bg-tertiary-fixed", rot: -30 },
  { x: 178, y: -24, shape: "pill", w: 18, h: 8, color: "bg-primary-fixed-dim", rot: 35, opacity: 0.8 },
  { x: -158, y: 26, shape: "pill", w: 16, h: 7, color: "bg-secondary", rot: 15, opacity: 0.35 },
  { x: 152, y: 64, shape: "dot", w: 9, h: 9, color: "bg-tertiary-fixed-dim", rot: 0 },
  { x: -178, y: 112, shape: "dot", w: 8, h: 8, color: "bg-primary-fixed-dim", rot: 0 },
  { x: -104, y: 150, shape: "chip", w: 10, h: 10, color: "bg-tertiary-fixed", rot: 45 },
  { x: -34, y: 172, shape: "pill", w: 14, h: 6, color: "bg-error-container", rot: -10 },
  { x: 118, y: 140, shape: "pill", w: 16, h: 8, color: "bg-secondary-fixed-dim", rot: -20 },
  { x: 180, y: 150, shape: "chip", w: 8, h: 13, color: "bg-primary-fixed", rot: 25 },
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
      <div className="relative flex min-h-[100dvh] select-none flex-col overflow-hidden bg-surface text-primary">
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
                className={`${styles.rise} mx-auto mt-1.5 max-w-[300px] text-[15px] font-semibold leading-relaxed text-on-surface-variant`}
                style={{ animationDelay: "700ms" }}
              >
                {perfect
                  ? `${total} 道题全部一次答对，${lesson.title}记得很牢。`
                  : `你改正了 ${fixed} 道错题，下次见到它们就不怕了。`}
              </p>
            </div>

            <div className="mt-6 grid grid-cols-3 gap-2.5">
              <StatCard
                delay={900}
                icon={<CoinIcon size={16} />}
                iconClass="text-tertiary-container"
                label="铜钱"
                value={`+${xpShown}`}
                valueClass="text-primary"
                chip={perfect ? "含全对 +5" : "完成本课"}
                chipTone="honey"
              />
              <StatCard
                delay={1050}
                icon={<TargetIcon size={16} />}
                iconClass="text-secondary"
                label="正确率"
                value={`${accShown}%`}
                valueClass="text-secondary"
                chip={accuracyChip(accuracy)}
                chipTone="mint"
              />
              <StatCard
                delay={1200}
                icon={<TimerIcon size={16} />}
                iconClass="text-primary"
                label="用时"
                value={formatTime(secShown)}
                valueClass="text-primary"
                chip={speedChip(seconds / total)}
                chipTone="apricot"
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
              className={tactile("honey", 5, "flex w-full items-center justify-center gap-2 rounded-full border-0 py-4 text-[17px] font-extrabold")}
            >
              {claimed ? (
                <>
                  <CheckIcon size={20} />
                  已领取 +{xp} 铜钱
                </>
              ) : (
                <>
                  领取 {xp} 枚铜钱
                  <ArrowRightIcon size={20} />
                </>
              )}
            </button>
            {/* 有错题时才给「再练一遍」，全对时不打扰。 */}
            {!perfect && (
              <Link
                href="/chapter-map/lesson"
                replace
                className="flex items-center justify-center gap-1 rounded-full py-2.5 text-[14px] font-bold text-on-surface-variant transition-colors hover:text-primary active:scale-95"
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
              className={`${styles.drift} block ${p.color}`}
              style={
                {
                  width: p.w,
                  height: p.h,
                  marginLeft: -p.w / 2,
                  marginTop: -p.h / 2,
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
        className={`${styles.pillIn} relative z-10 flex items-center gap-1.5 overflow-hidden rounded-full bg-tertiary-fixed px-4 py-1.5 text-[13px] font-bold tracking-wide text-on-tertiary-fixed shadow-edge-sm shadow-tertiary-container/25`}
      >
        <span className="text-tertiary-container">
          <StarIcon size={15} />
        </span>
        {lessonTitle} 已完成
        <span className={styles.shimmer} aria-hidden="true" />
      </div>

      {/* Coinny 舞台：光晕 + 底座 + 两侧小徽章 */}
      <div className="relative mt-3 flex h-[220px] w-[220px] items-center justify-center">
        <div
          aria-hidden="true"
          className={`${styles.glow} absolute h-60 w-60 rounded-full bg-linear-to-tr from-secondary-fixed/40 via-tertiary-fixed/30 to-primary-fixed/20 blur-2xl`}
        />
        <div
          aria-hidden="true"
          className="absolute bottom-2 h-7 w-36 rounded-full bg-surface-container-high/80 blur-[2px]"
        />
        <div className={`${styles.hero} relative drop-shadow-hero`}>
          <CoinnyRive size={200} mood="celebrate" />
        </div>
        <Badge className="-right-1 top-1" delay={950} size={30}>
          <span className="text-tertiary-fixed-dim">
            <StarIcon size={18} />
          </span>
        </Badge>
        <Badge className="-left-2 top-14" delay={1100} size={26}>
          <span className="text-secondary">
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
        className={`${styles.bob} flex items-center justify-center rounded-full bg-white shadow-edge-sm shadow-primary-container/15`}
        style={
          {
            width: size,
            height: size,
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
  iconClass,
  label,
  value,
  valueClass,
  chip,
  chipTone,
}: {
  delay: number;
  icon: ReactNode;
  iconClass: string;
  label: string;
  value: string;
  valueClass: string;
  chip: string;
  chipTone: ChipTone;
}) {
  return (
    <div
      className={`${styles.rise} ${biscuitCard} flex flex-col items-center px-1.5 py-3`}
      style={{ animationDelay: `${delay}ms` }}
    >
      <div className="flex items-center gap-1 text-[12px] font-bold text-on-surface-variant">
        <span className={iconClass}>{icon}</span>
        {label}
      </div>
      <p className={`my-1.5 text-[22px] font-extrabold leading-tight tabular-nums ${valueClass}`}>{value}</p>
      <Chip tone={chipTone}>{chip}</Chip>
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

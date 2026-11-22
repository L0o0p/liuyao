"use client";

import { useRouter } from "next/navigation";
import { useEffect, useState, type CSSProperties, type ReactNode } from "react";
import { CoinnyFileProvider, CoinnyRive } from "../../CoinnyRive";
import { chapters, progress } from "../../data";
import { BoltIcon, ShareIcon, TargetIcon, TimerIcon } from "../../icons";
import styles from "../lesson.module.css";

const chapter = chapters[progress.chapterIndex];
const lesson = chapter.nodes[progress.nodeIndex];
const tone = chapter.tone;

// 彩纸位置写死，服务端和客户端渲染一致，不会水合报错。
const confetti = [
  { left: 6, size: 12, color: "#FFC800", delay: 0.1, dur: 2.8, spin: 300 },
  { left: 14, size: 8, color: "#1CB0F6", delay: 1.2, dur: 3.1, spin: -260 },
  { left: 23, size: 10, color: tone.node, delay: 0.6, dur: 2.5, spin: 420 },
  { left: 31, size: 7, color: "#FF9600", delay: 1.8, dur: 3.3, spin: -380 },
  { left: 42, size: 11, color: "#FFC800", delay: 0.3, dur: 2.9, spin: 330 },
  { left: 52, size: 8, color: "#CE82FF", delay: 1.5, dur: 2.6, spin: -300 },
  { left: 61, size: 12, color: "#1CB0F6", delay: 0.9, dur: 3.2, spin: 360 },
  { left: 70, size: 7, color: "#FFC800", delay: 2.1, dur: 2.7, spin: -420 },
  { left: 78, size: 10, color: tone.node, delay: 0.2, dur: 3, spin: 280 },
  { left: 86, size: 9, color: "#FF9600", delay: 1.1, dur: 2.5, spin: -340 },
  { left: 93, size: 12, color: "#FFC800", delay: 1.7, dur: 3.4, spin: 390 },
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
  const [toast, setToast] = useState<string | null>(null);
  const perfect = fixed === 0;

  const xpShown = useCountUp(xp, 900, 900);
  const accShown = useCountUp(accuracy, 900, 1050);
  const secShown = useCountUp(seconds, 900, 1200);

  const claim = () => router.push("/chapter-map");

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Enter") router.push("/chapter-map");
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [router]);

  useEffect(() => {
    if (!toast) return;
    const t = window.setTimeout(() => setToast(null), 2000);
    return () => window.clearTimeout(t);
  }, [toast]);

  const share = async () => {
    const text = `我在「六爻入门速记」完成了「${chapter.title} · ${lesson.title}」，正确率 ${accuracy}%，用时 ${formatTime(seconds)}。`;
    try {
      if (navigator.share) {
        await navigator.share({ title: "六爻入门速记", text });
        return;
      }
      await navigator.clipboard.writeText(text);
      setToast("已复制，可以粘贴给朋友");
    } catch (err) {
      // 用户取消分享不算错误。
      if (err instanceof Error && err.name !== "AbortError") setToast("分享失败，请稍后再试");
    }
  };

  return (
    <CoinnyFileProvider>
      <div className="relative flex min-h-[100dvh] select-none flex-col overflow-hidden bg-[#fffdf7] text-[#3c3c3c]">
        <div className="mx-auto flex w-full max-w-md flex-1 flex-col px-5">
          {/* 斜着的彩带 + Coinny，对应多邻国完成页的贴纸横幅 */}
          <section className="relative h-[330px] shrink-0" aria-hidden="true">
            <div
              className={`${styles.band} absolute -left-1/4 -right-1/4 top-[70px] h-[190px]`}
              style={{
                backgroundColor: `${tone.node}40`,
                clipPath:
                  "polygon(0 10%, 38% 10%, 41% 0, 43% 9%, 100% 9%, 100% 90%, 62% 90%, 59% 100%, 57% 91%, 0 91%)",
              }}
            >
              <div className="absolute inset-x-0 top-[38%] h-[24%]" style={{ backgroundColor: `${tone.node}26` }} />
            </div>
            {confetti.map((c, i) => (
              <span
                key={i}
                className={styles.confetti}
                style={
                  {
                    left: `${c.left}%`,
                    width: c.size,
                    height: c.size,
                    backgroundColor: c.color,
                    "--delay": `${c.delay}s`,
                    "--dur": `${c.dur}s`,
                    "--spin": `${c.spin}deg`,
                    "--fall": "560px",
                  } as CSSProperties
                }
              />
            ))}
            <div className={`${styles.hero} absolute left-1/2 top-[40px] -ml-[120px]`}>
              <div className="absolute inset-6 rounded-full bg-white/70 blur-2xl" />
              <div className="relative">
                <CoinnyRive size={240} autoReplay />
              </div>
            </div>
          </section>

          <div className="text-center">
            <h1
              className={`${styles.title} text-[34px] font-extrabold leading-tight text-[#CC7A00]`}
              style={{ animationDelay: "450ms" }}
            >
              {perfect ? "完美通关！" : "课程完成！"}
            </h1>
            <p
              className={`${styles.rise} mx-auto mt-2 max-w-[300px] text-[17px] font-semibold leading-snug text-[#51443c]`}
              style={{ animationDelay: "650ms" }}
            >
              {perfect
                ? `${total} 道题全部一次答对，${lesson.title}记得很牢。`
                : `你改正了 ${fixed} 道错题，下次见到它们就不怕了。`}
            </p>
          </div>

          <div className="mt-7 grid grid-cols-3 gap-3">
            <StatCard
              label="总经验"
              color="#FFC800"
              labelColor="#5C3A00"
              valueColor="#D98200"
              icon={<BoltIcon size={22} />}
              value={String(xpShown)}
              delay={800}
            />
            <StatCard
              label="正确率"
              color={tone.node}
              labelColor="#FFFFFF"
              valueColor={tone.nodeShadow}
              icon={<TargetIcon size={22} />}
              value={`${accShown}%`}
              delay={950}
            />
            <StatCard
              label="用时"
              color="#1CB0F6"
              labelColor="#FFFFFF"
              valueColor="#1899D6"
              icon={<TimerIcon size={22} />}
              value={formatTime(secShown)}
              delay={1100}
            />
          </div>

          <div className="flex-1" />

          <div
            className={`${styles.rise} flex gap-3 pb-[max(24px,env(safe-area-inset-bottom))] pt-8`}
            style={{ animationDelay: "1300ms" }}
          >
            <button
              type="button"
              aria-label="分享成绩"
              onClick={share}
              className={`${styles.tactile} flex w-[58px] shrink-0 items-center justify-center rounded-2xl border-2 border-[#E5E5E5] text-[#1CB0F6]`}
              style={{ "--face": "#FFFFFF", "--edge": "#E5E5E5" } as CSSProperties}
            >
              <ShareIcon size={24} />
            </button>
            <button
              type="button"
              onClick={claim}
              autoFocus
              className={`${styles.tactile} flex-1 rounded-2xl py-3.5 text-[17px] font-extrabold tracking-[0.12em] text-white`}
              style={{ "--face": tone.node, "--edge": tone.nodeShadow } as CSSProperties}
            >
              领取 {xp} 经验
            </button>
          </div>
        </div>

        {toast && (
          <div
            role="status"
            className="fixed left-1/2 top-5 z-50 -translate-x-1/2 rounded-2xl border-2 border-[#7b4e2d] bg-[#fffdf7] px-4 py-2.5 text-[14px] font-bold text-[#603718] shadow-[0_4px_0_#7b4e2d]"
          >
            {toast}
          </div>
        )}
      </div>
    </CoinnyFileProvider>
  );
}

function StatCard({
  label,
  color,
  labelColor,
  valueColor,
  icon,
  value,
  delay,
}: {
  label: string;
  color: string;
  labelColor: string;
  valueColor: string;
  icon: ReactNode;
  value: string;
  delay: number;
}) {
  return (
    <div
      className={`${styles.rise} overflow-hidden rounded-2xl border-2`}
      style={{ borderColor: color, backgroundColor: color, animationDelay: `${delay}ms` }}
    >
      <p className="py-1 text-center text-[12px] font-extrabold tracking-[0.12em]" style={{ color: labelColor }}>
        {label}
      </p>
      <div
        className="flex items-center justify-center gap-1.5 rounded-[14px] bg-white py-3.5 text-[20px] font-extrabold tabular-nums"
        style={{ color: valueColor }}
      >
        {icon}
        {value}
      </div>
    </div>
  );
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

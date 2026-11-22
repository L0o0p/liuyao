"use client";

import { useRouter } from "next/navigation";
import { useCallback, useEffect, useRef, useState, type CSSProperties } from "react";
import { chapters, progress } from "../data";
import { CheckCircleIcon, CloseIcon, FlameIcon, XCircleIcon } from "../icons";
import styles from "./lesson.module.css";
import { BASE_XP, PERFECT_BONUS_XP, lessonQuestions, type Question } from "./questions";

const chapter = chapters[progress.chapterIndex];
const lesson = chapter.nodes[progress.nodeIndex];
const tone = chapter.tone;
const byId = new Map(lessonQuestions.map((q) => [q.id, q]));

type Checked = { correct: boolean } | null;

export default function Lesson() {
  const router = useRouter();
  // 答错的题会排到队尾再出一次，全部答对才算这一课完成（和多邻国一样）。
  const [queue, setQueue] = useState(() => lessonQuestions.map((q) => q.id));
  const [cursor, setCursor] = useState(0);
  const [selected, setSelected] = useState<string | null>(null);
  const [checked, setChecked] = useState<Checked>(null);
  const [solved, setSolved] = useState(0);
  const [combo, setCombo] = useState(0);
  const [missed, setMissed] = useState<Set<string>>(() => new Set());
  const [exitOpen, setExitOpen] = useState(false);
  const startedAt = useRef(0);

  useEffect(() => {
    startedAt.current = Date.now();
    router.prefetch("/chapter-map/lesson/complete");
  }, [router]);

  const question = byId.get(queue[cursor]) as Question;
  const total = lessonQuestions.length;

  const check = useCallback(() => {
    if (!selected || checked) return;
    const correct = selected === question.answer;
    setChecked({ correct });
    if (correct) {
      setSolved((n) => n + 1);
      setCombo((n) => n + 1);
    } else {
      setCombo(0);
      setMissed((prev) => new Set(prev).add(question.id));
      setQueue((prev) => [...prev, question.id]);
      navigator.vibrate?.(40);
    }
  }, [selected, checked, question]);

  const next = useCallback(() => {
    if (!checked) return;
    // 答错时队列已经多了一题，所以这里看的是更新后的长度。
    if (cursor + 1 >= queue.length) {
      const firstTry = total - missed.size;
      const params = new URLSearchParams({
        xp: String(BASE_XP + (missed.size === 0 ? PERFECT_BONUS_XP : 0)),
        acc: String(Math.round((firstTry / total) * 100)),
        sec: String(Math.max(1, Math.round((Date.now() - startedAt.current) / 1000))),
        fixed: String(missed.size),
        total: String(total),
      });
      // replace：从完成页返回时回到地图，而不是回到做完的题。
      router.replace(`/chapter-map/lesson/complete?${params}`);
      return;
    }
    setCursor((i) => i + 1);
    setSelected(null);
    setChecked(null);
  }, [checked, cursor, queue.length, total, missed, router]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        setExitOpen((open) => !open);
        return;
      }
      if (exitOpen) return;
      const n = Number(e.key);
      if (!checked && n >= 1 && n <= question.options.length) {
        setSelected(question.options[n - 1]);
      } else if (e.key === "Enter") {
        e.preventDefault();
        if (checked) next();
        else check();
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [checked, question, check, next, exitOpen]);

  return (
    <div className="flex h-[100dvh] select-none flex-col bg-[#fffdf7] text-[#3c3c3c]">
      <header className="mx-auto flex w-full max-w-xl items-center gap-4 px-4 pb-2 pt-5">
        <button
          type="button"
          aria-label="退出这一课"
          onClick={() => setExitOpen(true)}
          className="rounded-lg p-1 text-[#AFAFAF] transition-colors hover:text-[#777]"
        >
          <CloseIcon size={26} />
        </button>
        <div className="relative flex-1">
          {combo >= 2 && (
            <p
              key={combo}
              className={`${styles.comboIn} absolute -top-6 left-0 flex items-center gap-1 text-[13px] font-extrabold text-[#FF9600]`}
            >
              <FlameIcon size={15} />
              连对 {combo} 题
            </p>
          )}
          <div
            className="h-4 overflow-hidden rounded-full bg-[#E5E5E5]"
            role="progressbar"
            aria-valuemin={0}
            aria-valuemax={total}
            aria-valuenow={solved}
            aria-label="本课进度"
          >
            <div
              className={`${styles.progressFill} relative h-full rounded-full`}
              style={{ width: `${Math.max(solved / total, 0.04) * 100}%`, backgroundColor: tone.node }}
            >
              <span className="absolute inset-x-2 top-[3px] h-[4px] rounded-full bg-white/30" />
            </div>
          </div>
        </div>
      </header>

      <main className="mx-auto flex w-full max-w-xl flex-1 flex-col overflow-y-auto px-4 pb-6 pt-6">
        <div key={`${question.id}-${cursor}`} className={styles.questionIn}>
          <p className="text-[13px] font-extrabold tracking-[0.12em]" style={{ color: tone.nodeShadow }}>
            {missed.has(question.id) && cursor >= total ? "再试一次 · " : ""}
            {question.kind}
          </p>
          <h1 className="mt-1 text-[24px] font-extrabold leading-tight text-[#3c3c3c]">选择正确的答案</h1>

          <div className="mt-6 flex items-end gap-2">
            {/* eslint-disable-next-line @next/next/no-img-element -- 13KB 的小图，直接用 img */}
            <img src="/coinny-poster.png" alt="" width={96} height={96} className="shrink-0" />
            <div className="relative mb-6 rounded-2xl border-2 border-[#E5E5E5] bg-white px-4 py-3 text-[20px] font-bold leading-snug">
              {question.prompt}
              <span className="absolute -left-[9px] bottom-4 h-4 w-4 rotate-45 border-b-2 border-l-2 border-[#E5E5E5] bg-white" />
            </div>
          </div>

          <div className="mt-4 flex flex-col gap-3" role="radiogroup" aria-label="选项">
            {question.options.map((option) => (
              <OptionButton
                key={option}
                label={option}
                state={optionState(option, question.answer, selected, checked)}
                disabled={!!checked}
                onClick={() => setSelected(option)}
              />
            ))}
          </div>
        </div>
      </main>

      <Footer
        checked={checked}
        question={question}
        canCheck={!!selected}
        onCheck={check}
        onNext={next}
      />

      {exitOpen && (
        <ExitSheet onStay={() => setExitOpen(false)} onLeave={() => router.push("/chapter-map")} />
      )}
    </div>
  );
}

type OptionState = "idle" | "selected" | "right" | "wrong" | "faded";

function optionState(option: string, answer: string, selected: string | null, checked: Checked): OptionState {
  if (!checked) return option === selected ? "selected" : "idle";
  if (option === answer) return "right";
  if (option === selected) return "wrong";
  return "faded";
}

const optionColors: Record<OptionState, { border: string; face: string; text: string }> = {
  idle: { border: "#E5E5E5", face: "#FFFFFF", text: "#3C3C3C" },
  selected: { border: "#84D8FF", face: "#DDF4FF", text: "#1899D6" },
  right: { border: "#A5ED6E", face: "#D7FFB8", text: "#58A700" },
  wrong: { border: "#FFB2B2", face: "#FFDFE0", text: "#EA2B2B" },
  faded: { border: "#E5E5E5", face: "#FFFFFF", text: "#AFAFAF" },
};

function OptionButton({
  label,
  state,
  disabled,
  onClick,
}: {
  label: string;
  state: OptionState;
  disabled: boolean;
  onClick: () => void;
}) {
  const c = optionColors[state];
  const anim = state === "right" ? styles.pop : state === "wrong" ? styles.shake : "";
  return (
    <button
      type="button"
      role="radio"
      aria-checked={state === "selected" || state === "wrong" || state === "right"}
      disabled={disabled}
      onClick={onClick}
      className={`${styles.tactile} ${anim} flex min-h-[60px] w-full items-center justify-center rounded-2xl border-2 px-4 py-3 text-[20px] font-extrabold disabled:cursor-default`}
      style={{ "--face": c.face, "--edge": c.border, borderColor: c.border, color: c.text } as CSSProperties}
    >
      {label}
    </button>
  );
}

function Footer({
  checked,
  question,
  canCheck,
  onCheck,
  onNext,
}: {
  checked: Checked;
  question: Question;
  canCheck: boolean;
  onCheck: () => void;
  onNext: () => void;
}) {
  const pad = "px-4 pb-[max(20px,env(safe-area-inset-bottom))] pt-4";

  if (!checked) {
    return (
      <footer className={`border-t-2 border-[#E5E5E5] ${pad}`}>
        <div className="mx-auto max-w-xl">
          <ActionButton
            label="检查"
            disabled={!canCheck}
            face={tone.node}
            edge={tone.nodeShadow}
            onClick={onCheck}
          />
        </div>
      </footer>
    );
  }

  const ok = checked.correct;
  return (
    <footer
      className={`${styles.sheetUp} ${pad}`}
      style={{ backgroundColor: ok ? "#D7FFB8" : "#FFDFE0" }}
      role="status"
      aria-live="polite"
    >
      <div className="mx-auto max-w-xl">
        <div className="flex items-start gap-3" style={{ color: ok ? "#58A700" : "#EA2B2B" }}>
          <span className="mt-0.5 shrink-0">{ok ? <CheckCircleIcon size={32} /> : <XCircleIcon size={32} />}</span>
          <div className="min-w-0">
            <p className="text-[22px] font-extrabold leading-tight">{ok ? pickPraise(question.id) : "正确答案："}</p>
            {!ok && <p className="mt-0.5 text-[18px] font-extrabold">{question.answer}</p>}
            {!ok && <p className="mt-1 text-[15px] font-semibold leading-snug opacity-90">{question.explain}</p>}
          </div>
        </div>
        <div className="mt-4">
          <ActionButton
            label={ok ? "继续" : "知道了"}
            face={ok ? "#58CC02" : "#FF4B4B"}
            edge={ok ? "#58A700" : "#EA2B2B"}
            onClick={onNext}
            autoFocus
          />
        </div>
      </div>
    </footer>
  );
}

const praises = ["答对了！", "太棒了！", "完全正确！", "记得真牢！"];

/** 按题目固定挑一句，避免重渲染时换来换去。 */
function pickPraise(id: string) {
  let h = 0;
  for (const ch of id) h = (h * 31 + ch.charCodeAt(0)) >>> 0;
  return praises[h % praises.length];
}

function ActionButton({
  label,
  face,
  edge,
  disabled,
  onClick,
  autoFocus,
}: {
  label: string;
  face: string;
  edge: string;
  disabled?: boolean;
  onClick: () => void;
  autoFocus?: boolean;
}) {
  return (
    <button
      type="button"
      disabled={disabled}
      onClick={onClick}
      autoFocus={autoFocus}
      className={`${styles.tactile} w-full rounded-2xl py-3.5 text-[17px] font-extrabold tracking-[0.08em] text-white disabled:cursor-not-allowed disabled:text-[#AFAFAF] disabled:shadow-none`}
      style={{ "--face": disabled ? "#E5E5E5" : face, "--edge": edge } as CSSProperties}
    >
      {label}
    </button>
  );
}

function ExitSheet({ onStay, onLeave }: { onStay: () => void; onLeave: () => void }) {
  return (
    <div className="fixed inset-0 z-50 flex items-end bg-black/40" onClick={onStay}>
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="exit-title"
        className={`${styles.sheetUp} w-full rounded-t-3xl bg-white px-5 pb-[max(24px,env(safe-area-inset-bottom))] pt-6`}
        onClick={(e) => e.stopPropagation()}
      >
        <div className="mx-auto max-w-xl text-center">
          {/* eslint-disable-next-line @next/next/no-img-element -- 13KB 的小图，直接用 img */}
          <img src="/coinny-poster.png" alt="" width={96} height={96} className="mx-auto" />
          <p id="exit-title" className="mt-2 text-[20px] font-extrabold text-[#3c3c3c]">
            等等，先别走！
          </p>
          <p className="mt-1 text-[15px] font-semibold text-[#777]">
            现在退出，「{chapter.title} · {lesson.title}」这一课的进度不会保存。
          </p>
          <div className="mt-5 space-y-3">
            <ActionButton label="继续学习" face="#1CB0F6" edge="#1899D6" onClick={onStay} autoFocus />
            <button
              type="button"
              onClick={onLeave}
              className="w-full rounded-2xl py-3 text-[16px] font-extrabold tracking-[0.08em] text-[#EA2B2B] hover:bg-[#FFDFE0]/50"
            >
              退出
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}

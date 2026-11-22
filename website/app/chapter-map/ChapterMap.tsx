"use client";

import Link from "next/link";
import {
  useCallback,
  useEffect,
  useRef,
  useState,
  type ComponentType,
  type ReactNode,
  type Ref,
} from "react";
import { BubbleTail, Chip, inkCard, tactile } from "../design/ui";
import styles from "./chapter-map.module.css";
import { CoinnyFileProvider, CoinnyRive } from "./CoinnyRive";
import {
  chapters,
  lessonNumber,
  nodeOffset,
  nodeStatus,
  progress,
  stats,
  type Chapter,
  type NodeKind,
  type NodeStatus,
  type PathNode,
} from "./data";
import {
  ArrowDownIcon,
  BoltIcon,
  BookIcon,
  CalendarIcon,
  CheckCircleIcon,
  CheckIcon,
  ChestIcon,
  ClockIcon,
  CoinIcon,
  CompassIcon,
  FlameIcon,
  HandIcon,
  LightbulbIcon,
  LockIcon,
  MapIcon,
  NotebookIcon,
  PencilIcon,
  PlayIcon,
  ReviewIcon,
  StarIcon,
  TimerIcon,
  TrophyIcon,
  UserIcon,
} from "./icons";

const kindIcon: Record<Exclude<NodeKind, "chest">, ComponentType<{ size?: number }>> = {
  star: StarIcon,
  book: BookIcon,
  compass: CompassIcon,
  clock: ClockIcon,
  hand: HandIcon,
  pencil: PencilIcon,
  review: ReviewIcon,
  trophy: TrophyIcon,
};

const coinnyLines = [
  "子丑寅卯辰巳午未申酉戌亥，一口气背完！",
  "答错没关系，错题过几天会再出现。",
  "每天一组，比一次背完记得牢。",
  "我是铜钱，摇卦也要靠我。",
];

type Jump = "up" | "down" | null;
type ChapterState = "done" | "current" | "locked";
/** 在节点状态之上多分出一个「下一课」：当前课后面紧挨的那个，用白底提示快解锁了。 */
type NodeLook = NodeStatus | "next";

function chapterState(ci: number): ChapterState {
  if (ci < progress.chapterIndex) return "done";
  if (ci > progress.chapterIndex) return "locked";
  return "current";
}

function lessonsOf(chapter: Chapter) {
  return chapter.nodes.filter((n) => n.kind !== "chest" && n.kind !== "trophy");
}

function lessonsDone(ci: number) {
  const ch = chapters[ci];
  const state = chapterState(ci);
  if (state === "done") return lessonsOf(ch).length;
  if (state === "locked") return 0;
  return lessonNumber(ch, progress.nodeIndex).index - 1;
}

export default function ChapterMap() {
  const [activeChapter, setActiveChapter] = useState(progress.chapterIndex);
  const [openNode, setOpenNode] = useState<string | null>(null);
  const [toast, setToast] = useState<{ id: number; text: string } | null>(null);
  const [jump, setJump] = useState<Jump>(null);

  const headerRef = useRef<HTMLElement>(null);
  const sectionRefs = useRef<(HTMLElement | null)[]>([]);
  const currentNodeRef = useRef<HTMLDivElement>(null);

  const showToast = useCallback((text: string) => {
    setToast({ id: Date.now(), text });
  }, []);

  useEffect(() => {
    if (!toast) return;
    const timer = window.setTimeout(() => setToast(null), 2200);
    return () => window.clearTimeout(timer);
  }, [toast]);

  const scrollToCurrent = useCallback((behavior: ScrollBehavior) => {
    const node = currentNodeRef.current;
    if (!node) return;
    const rect = node.getBoundingClientRect();
    const top = rect.top + window.scrollY - window.innerHeight / 2 + rect.height / 2;
    window.scrollTo({ top, behavior });
  }, []);

  // 打开时直接停在当前这一课，和多邻国一样。
  useEffect(() => {
    scrollToCurrent("instant");
  }, [scrollToCurrent]);

  // 记下滑到了哪一章（顶栏的对照表按钮用）；当前课滑出屏幕时出现回到当前课的按钮。
  useEffect(() => {
    let frame = 0;
    const update = () => {
      frame = 0;
      const headerBottom = headerRef.current?.getBoundingClientRect().bottom ?? 0;
      let index = 0;
      sectionRefs.current.forEach((el, i) => {
        if (el && el.getBoundingClientRect().top <= headerBottom + 8) index = i;
      });
      setActiveChapter(index);

      const node = currentNodeRef.current;
      if (node) {
        const r = node.getBoundingClientRect();
        const visible = r.bottom > headerBottom && r.top < window.innerHeight - 96;
        setJump(visible ? null : r.top < headerBottom ? "up" : "down");
      }
    };
    const onScroll = () => {
      if (!frame) frame = window.requestAnimationFrame(update);
    };
    update();
    window.addEventListener("scroll", onScroll, { passive: true });
    window.addEventListener("resize", onScroll);
    return () => {
      window.removeEventListener("scroll", onScroll);
      window.removeEventListener("resize", onScroll);
      if (frame) window.cancelAnimationFrame(frame);
    };
  }, []);

  useEffect(() => {
    if (!openNode) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") setOpenNode(null);
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [openNode]);

  return (
    <div className="bg-paper-dots min-h-screen select-none text-primary [-webkit-tap-highlight-color:transparent]">
      <TopBar
        ref={headerRef}
        onTap={showToast}
        onBook={() => showToast(`演示页面：这里会打开「${chapters[activeChapter].title}」对照表`)}
      />

      <div className="relative mx-auto w-full max-w-md">
        <CoinnyFileProvider>
          <main className="px-4 pb-44 pt-4">
            {chapters.map((ch, ci) => (
              <section
                key={ch.id}
                ref={(el) => {
                  sectionRefs.current[ci] = el;
                }}
              >
                {(ci === 0 || chapters[ci - 1].stage !== ch.stage) && <StageHeading chapter={ch} first={ci === 0} />}
                <ChapterBanner chapter={ch} index={ci} onTap={showToast} />
                <div className="relative pb-4 pt-6">
                  {ch.nodes.map((node, ni) => {
                    const status = nodeStatus(ci, ni);
                    const look: NodeLook =
                      status === "locked" && ci === progress.chapterIndex && ni === progress.nodeIndex + 1
                        ? "next"
                        : status;
                    return (
                      <PathRow
                        key={node.id}
                        chapter={ch}
                        chapterIndex={ci}
                        node={node}
                        nodeIndex={ni}
                        look={look}
                        open={openNode === node.id}
                        onToggle={() => setOpenNode((cur) => (cur === node.id ? null : node.id))}
                        onToast={(text) => {
                          setOpenNode(null);
                          showToast(text);
                        }}
                        onMascot={() =>
                          showToast(coinnyLines[Math.floor(Math.random() * coinnyLines.length)])
                        }
                        currentRef={status === "current" ? currentNodeRef : undefined}
                      />
                    );
                  })}
                </div>
              </section>
            ))}
            <p className="pt-10 text-center text-[13px] font-bold text-outline">更多章节整理中</p>
          </main>
        </CoinnyFileProvider>

        {openNode && (
          <div className="fixed inset-0 z-20" aria-hidden="true" onClick={() => setOpenNode(null)} />
        )}

        {jump && (
          <div className="pointer-events-none fixed inset-x-0 bottom-[104px] z-30">
            <div className="mx-auto flex max-w-md justify-end px-4">
              <button
                type="button"
                aria-label={jump === "up" ? "回到当前课程（向上）" : "回到当前课程（向下）"}
                onClick={() => scrollToCurrent("smooth")}
                className={tactile("paper", 4, "pointer-events-auto flex h-14 w-14 items-center justify-center rounded-2xl border-2")}
              >
                <span style={{ transform: jump === "up" ? "rotate(180deg)" : undefined }}>
                  <ArrowDownIcon size={26} />
                </span>
              </button>
            </div>
          </div>
        )}
      </div>

      <BottomNav onTap={showToast} />

      {toast && (
        <div
          key={toast.id}
          role="status"
          className={`${styles.toast} fixed left-1/2 top-4 z-50 max-w-[86vw] rounded-2xl border-2 border-primary-container bg-card px-4 py-2.5 text-center text-[14px] font-bold leading-snug shadow-edge shadow-primary-container`}
        >
          {toast.text}
        </div>
      )}
    </div>
  );
}

function TopBar({
  ref,
  onTap,
  onBook,
}: {
  ref: Ref<HTMLElement>;
  onTap: (text: string) => void;
  onBook: () => void;
}) {
  const pills = [
    { key: "streak", icon: <FlameIcon size={15} />, iconClass: "text-map-orange", value: stats.streakDays, tip: `已连续学习 ${stats.streakDays} 天` },
    { key: "mastered", icon: <StarIcon size={15} />, iconClass: "text-tertiary-fixed-dim", value: stats.mastered, tip: `已掌握 ${stats.mastered} 个词条` },
    { key: "due", icon: <BoltIcon size={15} />, iconClass: "text-map-due", value: stats.dueToday, tip: `今天有 ${stats.dueToday} 条到期复习` },
  ];
  return (
    <header
      ref={ref}
      className="sticky top-0 z-40 w-full border-b-2 border-primary-container/15 bg-surface/95 shadow-edge-xs shadow-primary-container/6 backdrop-blur-md"
    >
      <div className="mx-auto flex h-14 max-w-md items-center justify-between px-4">
        <button
          type="button"
          onClick={() => onTap(`六爻入门速记 · 共 ${chapters.length} 章`)}
          className="flex items-center gap-1.5 rounded-full py-1 pr-2 text-[18px] font-extrabold tracking-tight"
        >
          <CoinIcon size={24} />
          爻爻爻
        </button>
        <div className="flex items-center gap-2">
          {pills.map((p) => (
            <button
              key={p.key}
              type="button"
              aria-label={p.tip}
              onClick={() => onTap(p.tip)}
              className="flex items-center gap-1 rounded-full border-[1.5px] border-outline-variant/60 bg-white px-2.5 py-1 text-[12px] font-extrabold shadow-edge-xs transition-transform active:translate-y-0.5"
            >
              <span className={p.iconClass}>{p.icon}</span>
              {p.value}
            </button>
          ))}
          <button
            type="button"
            aria-label="打开对照表"
            onClick={onBook}
            className="flex h-9 w-9 items-center justify-center rounded-full transition-colors hover:bg-surface-container"
          >
            <NotebookIcon size={20} />
          </button>
        </div>
      </div>
    </header>
  );
}

function StageHeading({ chapter, first }: { chapter: Chapter; first: boolean }) {
  return (
    <div className={`flex items-center gap-3 px-1 pb-3 ${first ? "pt-1" : "pt-8"}`}>
      <div className="h-[2px] flex-1 rounded-full bg-outline-variant/60" />
      <p className="text-[12px] font-extrabold tracking-[0.18em] text-outline">
        {chapter.stage} · {chapter.stageTitle}
      </p>
      <div className="h-[2px] flex-1 rounded-full bg-outline-variant/60" />
    </div>
  );
}

const bannerLook: Record<ChapterState, { card: string; title: string; button: string }> = {
  done: {
    card: "bg-map-stage-done border-secondary shadow-secondary",
    title: "text-primary",
    button: "text-secondary border-secondary/40 tactile-edge-secondary",
  },
  current: {
    card: "bg-map-stage-current border-primary-container shadow-primary-container",
    title: "text-primary",
    button: "text-primary border-primary-container/40 tactile-edge-primary-container",
  },
  locked: {
    card: "bg-surface-container-highest border-outline-variant opacity-75",
    title: "text-on-surface-variant",
    button: "",
  },
};

function ChapterBanner({
  chapter,
  index,
  onTap,
}: {
  chapter: Chapter;
  index: number;
  onTap: (text: string) => void;
}) {
  const state = chapterState(index);
  const look = bannerLook[state];

  return (
    <div
      className={`relative mt-3 flex items-center justify-between overflow-hidden rounded-2xl border-2 p-4 shadow-edge-md ${look.card}`}
    >
      <div className="relative z-10 min-w-0">
        {state === "done" && (
          <Chip tone="matcha">
            <CheckIcon size={12} />
            已通关
          </Chip>
        )}
        {state === "current" && (
          <Chip tone="ink">
            <span className="relative flex h-2 w-2">
              <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-map-ping opacity-75 motion-reduce:animate-none" />
              <span className="relative inline-flex h-2 w-2 rounded-full bg-map-ping" />
            </span>
            学习中
          </Chip>
        )}
        {state === "locked" && (
          <Chip tone="locked">
            <LockIcon size={12} />
            学完上一章解锁
          </Chip>
        )}
        <h2 className={`mt-1 text-[18px] font-extrabold tracking-wide ${look.title}`}>
          第 {index + 1} 章 · {chapter.title}
        </h2>
        <p className="mt-0.5 truncate text-[12px] font-semibold text-primary/80">
          {chapter.stageTitle} · 已学 {lessonsDone(index)}/{lessonsOf(chapter).length} 课
        </p>
      </div>

      {state === "locked" ? (
        <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-outline-variant bg-surface-container text-outline">
          <LockIcon size={18} />
        </div>
      ) : (
        <button
          type="button"
          onClick={() =>
            onTap(
              state === "done"
                ? `演示页面：这里会复习「${chapter.title}」`
                : `演示页面：这里会打开「${chapter.title}」对照表`,
            )
          }
          className={`tactile tactile-depth-3 relative z-10 flex shrink-0 items-center gap-1 rounded-full border bg-white px-3.5 py-1.5 text-[12px] font-bold ${look.button}`}
        >
          {state === "done" ? <ReviewIcon size={15} /> : <NotebookIcon size={15} />}
          {state === "done" ? "复习" : "对照表"}
        </button>
      )}

      {state === "done" && (
        <span className="pointer-events-none absolute -bottom-5 -right-3 text-secondary opacity-15">
          <CheckCircleIcon size={96} />
        </span>
      )}
    </div>
  );
}

function PathRow({
  chapter,
  chapterIndex,
  node,
  nodeIndex,
  look,
  open,
  onToggle,
  onToast,
  onMascot,
  currentRef,
}: {
  chapter: Chapter;
  chapterIndex: number;
  node: PathNode;
  nodeIndex: number;
  look: NodeLook;
  open: boolean;
  onToggle: () => void;
  onToast: (text: string) => void;
  onMascot: () => void;
  currentRef?: Ref<HTMLDivElement>;
}) {
  const offset = nodeOffset(chapterIndex, nodeIndex);
  const isCurrent = look === "current";
  return (
    <div className={`relative flex justify-center ${isCurrent ? "pb-9 pt-6" : "pb-7"} ${open ? "z-30" : "z-10"}`}>
      <div ref={currentRef} className="relative flex flex-col items-center" style={{ transform: `translateX(${offset}px)` }}>
        {isCurrent && <Mascot side={offset >= 0 ? "left" : "right"} onTap={onMascot} />}
        <Node node={node} look={look} open={open} onClick={onToggle} />
        <NodeLabel chapter={chapter} node={node} nodeIndex={nodeIndex} look={look} />
        {open && (
          <Popover chapter={chapter} node={node} nodeIndex={nodeIndex} look={look} offset={offset} onToast={onToast} />
        )}
      </div>
    </div>
  );
}

function statusLabel(look: NodeLook) {
  return look === "done" ? "已完成" : look === "current" ? "当前" : look === "next" ? "即将解锁" : "未解锁";
}

/** 节点的立体样式：面色 + 描边 + 投影色 + 厚度。 */
const nodeLook = {
  done: "bg-secondary-container border-secondary text-secondary tactile-edge-secondary tactile-depth-5",
  trophyDone: "bg-map-gold border-map-gold-edge text-white tactile-edge-map-gold-edge tactile-depth-5",
  current: "bg-map-gold border-white text-white tactile-edge-map-gold-edge tactile-depth-7",
  next: "bg-white border-outline-variant text-primary tactile-edge-outline tactile-depth-3",
  locked: "bg-map-locked border-white/60 text-outline tactile-edge-map-locked-edge tactile-depth-6",
  chestOpen: "bg-map-orange border-white/40 text-white tactile-edge-map-orange-edge tactile-depth-6",
};

function Node({ node, look, open, onClick }: { node: PathNode; look: NodeLook; open: boolean; onClick: () => void }) {
  const common = {
    type: "button" as const,
    "aria-label": `${node.title}（${statusLabel(look)}）`,
    "aria-expanded": open,
    onClick,
  };

  if (node.kind === "chest") {
    const opened = look === "done";
    const live = opened || look === "current";
    return (
      <div className="relative">
        <button
          {...common}
          className={`tactile flex h-14 w-16 items-center justify-center rounded-2xl border-2 ${live ? nodeLook.chestOpen : nodeLook.locked}`}
        >
          {opened ? <StarIcon size={28} /> : <ChestIcon size={28} />}
        </button>
        {opened && (
          <span className="absolute -right-2 -top-2 rounded-full border border-map-orange-edge bg-white px-1.5 text-[11px] font-bold text-map-orange-edge shadow-sm">
            已领
          </span>
        )}
      </div>
    );
  }

  const Icon = kindIcon[node.kind];

  if (look === "current") {
    return (
      <div className="relative flex h-24 w-24 items-center justify-center">
        <span
          aria-hidden="true"
          className={`${styles.pulseRing} pointer-events-none absolute h-28 w-28 rounded-full bg-map-stage-current/40`}
        />
        <svg className="pointer-events-none absolute h-24 w-24 -rotate-90" viewBox="0 0 100 100" aria-hidden="true">
          <circle cx="50" cy="50" r="44" fill="none" strokeWidth="7" className="stroke-surface-container-highest" />
          <circle
            cx="50"
            cy="50"
            r="44"
            fill="none"
            strokeWidth="7"
            strokeLinecap="round"
            pathLength={100}
            strokeDasharray={`${progress.lessonRatio * 100} 100`}
            className="stroke-map-orange"
          />
        </svg>
        <button
          {...common}
          className={`tactile relative flex h-[72px] w-[72px] items-center justify-center rounded-full border-4 ${nodeLook.current}`}
        >
          <PlayIcon size={30} />
        </button>
      </div>
    );
  }

  if (look === "done") {
    const trophy = node.kind === "trophy";
    return (
      <button
        {...common}
        className={`tactile flex h-16 w-16 items-center justify-center rounded-full border-2 ${trophy ? nodeLook.trophyDone : nodeLook.done}`}
      >
        {trophy ? <TrophyIcon size={28} /> : <CheckIcon size={30} />}
      </button>
    );
  }

  if (look === "next") {
    return (
      <div className="relative">
        <button {...common} className={`tactile flex h-16 w-16 items-center justify-center rounded-full border-2 ${nodeLook.next}`}>
          <Icon size={26} />
        </button>
        <span className="absolute -right-1 -top-1 flex h-3 w-3">
          <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-map-gold opacity-75 motion-reduce:animate-none" />
          <span className="relative inline-flex h-3 w-3 rounded-full bg-map-gold" />
        </span>
      </div>
    );
  }

  return (
    <button {...common} className={`tactile flex h-16 w-16 items-center justify-center rounded-full border-2 ${nodeLook.locked}`}>
      {node.kind === "trophy" ? <TrophyIcon size={26} /> : <LockIcon size={24} />}
    </button>
  );
}

function NodeLabel({
  chapter,
  node,
  nodeIndex,
  look,
}: {
  chapter: Chapter;
  node: PathNode;
  nodeIndex: number;
  look: NodeLook;
}) {
  const isLesson = node.kind !== "chest" && node.kind !== "trophy";
  const no = isLesson ? String(lessonNumber(chapter, nodeIndex).index).padStart(2, "0") + " " : "";
  const text =
    node.kind === "chest" ? (look === "done" ? "铜钱宝箱" : "神秘宝箱") : node.kind === "trophy" ? "本章通关" : node.title;

  const cls =
    look === "current"
      ? "mt-2.5 px-3.5 py-1 text-[12px] font-extrabold bg-primary-container text-white shadow-edge-xs shadow-on-primary-fixed"
      : look === "locked"
        ? "mt-2 border px-2.5 py-0.5 text-[11px] font-bold bg-surface-container-highest/60 border-outline-variant/40 text-outline"
        : `mt-2 border px-2.5 py-0.5 text-[11px] font-bold bg-white border-outline-variant/60 shadow-edge-xs ${look === "done" ? "text-secondary" : "text-on-surface-variant"}`;

  return (
    <span className={`whitespace-nowrap rounded-full ${cls}`}>
      {no}
      {text}
    </span>
  );
}

type Action =
  | { kind: "link"; label: string; href: string }
  | { kind: "toast"; label: string; toast: string; variant: "orange" | "matcha" }
  | { kind: "disabled"; label: string };

function Popover({
  chapter,
  node,
  nodeIndex,
  look,
  offset,
  onToast,
}: {
  chapter: Chapter;
  node: PathNode;
  nodeIndex: number;
  look: NodeLook;
  offset: number;
  onToast: (text: string) => void;
}) {
  const width = 304;
  // 卡片整体居中在屏幕上，小三角仍对准节点。
  const shift = -offset;
  const isLesson = node.kind !== "chest" && node.kind !== "trophy";
  const { index, total } = lessonNumber(chapter, nodeIndex);
  const locked = look === "locked" || look === "next";
  const cardRef = useRef<HTMLElement>(null);

  // 卡片在屏幕下半部打开时会被底部导航挡住，打开后滚到能完整看见的位置。
  useEffect(() => {
    const smooth = !window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    cardRef.current?.scrollIntoView({ block: "nearest", behavior: smooth ? "smooth" : "auto" });
  }, []);

  let chip = "";
  let title = `${chapter.title} · ${node.title}`;
  let detail = "";
  let showTip = false;
  let action: Action;

  if (isLesson) {
    chip = `第 ${index} 课 · 共 ${total} 课`;
    if (look === "current") {
      detail = `${chapter.stage} · ${chapter.stageTitle}`;
      showTip = true;
      action = { kind: "link", label: "开始闯关", href: "/chapter-map/lesson" };
    } else if (look === "done") {
      detail = "已完成，可以随时复习";
      showTip = true;
      action = { kind: "toast", label: "复习 +5 XP", toast: `演示页面：这里会复习「${title}」`, variant: "matcha" };
    } else {
      detail = "先完成前面的课程，才能解锁";
      action = { kind: "disabled", label: "未解锁" };
    }
  } else if (node.kind === "chest") {
    chip = "宝箱";
    title = look === "done" ? "铜钱宝箱" : "神秘宝箱";
    if (look === "done") {
      detail = "已经领过了，获得 20 枚铜钱";
      action = { kind: "disabled", label: "已领取" };
    } else if (look === "current") {
      detail = "学到这里了，打开看看";
      action = { kind: "toast", label: "打开宝箱", toast: "演示页面：这里会打开宝箱", variant: "orange" };
    } else {
      detail = "学完前面的课程就能打开";
      action = { kind: "disabled", label: "未解锁" };
    }
  } else {
    chip = "本章通关";
    title = `${chapter.title} · 通关`;
    if (look === "done") {
      detail = "本章已通关，可以做一次综合复习";
      action = { kind: "toast", label: "复习本章", toast: `演示页面：这里会复习「${chapter.title}」`, variant: "matcha" };
    } else {
      detail = "学完本章所有课程后通关";
      action = { kind: "disabled", label: "未解锁" };
    }
  }

  return (
    <section
      ref={cardRef}
      className={`${styles.popover} ${inkCard(locked)} absolute top-full z-30 mt-4 scroll-mb-[120px] scroll-mt-[80px] p-4 text-left`}
      style={{ width, left: `calc(50% - ${width / 2}px + ${shift}px)` }}
      onClick={(e) => e.stopPropagation()}
    >
      {/* 指向节点的小三角：外层描边色，内层白色 */}
      <span
        className={`absolute -top-3 h-0 w-0 border-x-[10px] border-b-[12px] border-x-transparent ${locked ? "border-b-outline-variant" : "border-b-primary-container"}`}
        style={{ left: width / 2 - shift - 10 }}
      />
      <span
        className="absolute -top-[9px] h-0 w-0 border-x-[8px] border-b-[10px] border-x-transparent border-b-white"
        style={{ left: width / 2 - shift - 8 }}
      />

      <div className="mb-2.5 flex items-center justify-between">
        <Chip tone="peach" size="md">
          <span className="text-map-orange">
            <FlameIcon size={13} />
          </span>
          {chip}
        </Chip>
        {isLesson && (
          <Chip tone="muted" size="md">
            <TimerIcon size={12} />约 2 分钟
          </Chip>
        )}
      </div>

      <h3 className={`text-[18px] font-extrabold tracking-tight ${locked ? "text-on-surface-variant" : "text-primary"}`}>
        {title}
      </h3>
      <p className="mt-0.5 text-[12px] font-medium text-on-surface-variant">{detail}</p>

      {showTip && (
        <div className="mt-3 flex items-start gap-2 rounded-2xl border border-map-stage-current bg-map-stage-current/20 p-2.5">
          <span className="mt-0.5 shrink-0 text-map-gold-edge">
            <LightbulbIcon size={16} />
          </span>
          <p className="text-[12px] leading-relaxed text-primary">{chapter.summary}</p>
        </div>
      )}

      {look === "current" && isLesson && (
        <div className="mt-3 flex items-center justify-between px-1 text-[12px] font-bold">
          <span className="flex items-center gap-1.5 text-on-surface-variant">
            <span className="text-feedback-correct">
              <CheckCircleIcon size={14} />
            </span>
            本章已学 {index - 1}/{total} 课
          </span>
          <span className="rounded-full border border-map-orange-edge/30 bg-primary-fixed/50 px-2 py-0.5 font-extrabold text-map-orange">
            通关 +10 XP
          </span>
        </div>
      )}

      <PopoverAction action={action} onToast={onToast} />
    </section>
  );
}

function PopoverAction({ action, onToast }: { action: Action; onToast: (text: string) => void }) {
  const base =
    "mt-3.5 flex w-full items-center justify-center gap-2 rounded-2xl border-2 py-3 text-[16px] font-extrabold tracking-wide";

  if (action.kind === "link") {
    return (
      // 只有当前这一课接了真正的做题页，其他节点仍然只弹提示。
      <Link href={action.href} className={tactile("orange", 5, base)}>
        {action.label}
        <BoltIcon size={18} />
        <span className="rounded-full bg-white/20 px-2 py-0.5 text-[12px] font-bold">+10 XP</span>
      </Link>
    );
  }

  if (action.kind === "toast") {
    return (
      <button type="button" onClick={() => onToast(action.toast)} className={tactile(action.variant, 5, base)}>
        {action.label}
      </button>
    );
  }

  return (
    <button type="button" disabled className={`${base} cursor-not-allowed border-map-locked bg-map-locked text-map-locked-edge`}>
      {action.label}
    </button>
  );
}

function Mascot({ side, onTap }: { side: "left" | "right"; onTap: () => void }) {
  // 节点偏右时 Coinny 站在左边，偏左时站右边，始终在路径的空位上。
  const pos = side === "left" ? "right-[calc(100%+18px)]" : "left-[calc(100%+18px)]";
  return (
    <div className={`pointer-events-none absolute top-[-34px] z-30 flex w-[120px] flex-col items-center ${pos}`}>
      <SpeechBubble>跟我背时辰吧！</SpeechBubble>
      <button
        type="button"
        aria-label="Coinny"
        onClick={onTap}
        className="pointer-events-auto relative block drop-shadow-mascot"
      >
        <CoinnyRive size={104} autoReplay />
      </button>
    </div>
  );
}

function SpeechBubble({ children }: { children: ReactNode }) {
  return (
    <div className="relative mb-1 whitespace-nowrap rounded-2xl border-2 border-primary-container bg-white px-3 py-1.5 text-[12px] font-extrabold tracking-tight shadow-edge-sm shadow-primary-container">
      {children}
      <BubbleTail />
    </div>
  );
}

function BottomNav({ onTap }: { onTap: (text: string) => void }) {
  const tabs = [
    { label: "今日", Icon: CalendarIcon },
    { label: "章节", Icon: MapIcon },
    { label: "我的", Icon: UserIcon },
  ];
  return (
    <nav className="fixed bottom-0 left-1/2 z-40 flex w-full max-w-md -translate-x-1/2 items-center justify-around rounded-t-[2rem] border-t-2 border-primary-container/20 bg-white px-4 pb-[max(20px,env(safe-area-inset-bottom))] pt-2 shadow-dock">
      {tabs.map(({ label, Icon }) => {
        const active = label === "章节";
        return (
          <button
            key={label}
            type="button"
            aria-current={active ? "page" : undefined}
            onClick={() => !active && onTap(`演示页面：这里会切到「${label}」`)}
            className={`flex flex-col items-center justify-center rounded-full px-5 py-1.5 text-[11px] font-bold transition-transform active:scale-95 ${
              active
                ? "bg-secondary-container text-on-secondary-fixed shadow-edge-xs shadow-primary-edge"
                : "text-on-surface-variant"
            }`}
          >
            <Icon size={22} />
            <span className="mt-0.5">{label}</span>
          </button>
        );
      })}
    </nav>
  );
}

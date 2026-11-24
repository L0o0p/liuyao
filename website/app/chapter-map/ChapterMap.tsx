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
  type StageId,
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

/**
 * 每个阶段一种饱和色（tokens.css 的 stage-*）。横幅、学完的节点、当前节点都用它，
 * 往下滑进新阶段时颜色跟着换。类名写全，Tailwind 才扫描得到。
 */
const stageLook: Record<
  StageId,
  {
    banner: string;
    divider: string;
    done: string;
    current: string;
    ring: string;
    pulse: string;
    ink: string;
    bubble: string;
  }
> = {
  symbols: {
    banner: "bg-stage-symbols text-stage-symbols-ink shadow-stage-symbols-edge",
    divider: "border-stage-symbols-edge/30",
    done: "bg-stage-symbols border-stage-symbols-edge text-stage-symbols-ink tactile-edge-stage-symbols-edge tactile-depth-6",
    current: "bg-stage-symbols border-white text-stage-symbols-ink tactile-edge-stage-symbols-edge tactile-depth-7",
    ring: "stroke-stage-symbols-edge",
    pulse: "bg-stage-symbols/40",
    ink: "text-stage-symbols-ink",
    bubble: "border-stage-symbols-edge text-stage-symbols-ink",
  },
  casting: {
    banner: "bg-stage-casting text-stage-casting-ink shadow-stage-casting-edge",
    divider: "border-stage-casting-edge/30",
    done: "bg-stage-casting border-stage-casting-edge text-stage-casting-ink tactile-edge-stage-casting-edge tactile-depth-6",
    current: "bg-stage-casting border-white text-stage-casting-ink tactile-edge-stage-casting-edge tactile-depth-7",
    ring: "stroke-stage-casting-edge",
    pulse: "bg-stage-casting/40",
    ink: "text-stage-casting-ink",
    bubble: "border-stage-casting-edge text-stage-casting-ink",
  },
  reading: {
    banner: "bg-stage-reading text-stage-reading-ink shadow-stage-reading-edge",
    divider: "border-stage-reading-edge/30",
    done: "bg-stage-reading border-stage-reading-edge text-stage-reading-ink tactile-edge-stage-reading-edge tactile-depth-6",
    current: "bg-stage-reading border-white text-stage-reading-ink tactile-edge-stage-reading-edge tactile-depth-7",
    ring: "stroke-stage-reading-edge",
    pulse: "bg-stage-reading/40",
    ink: "text-stage-reading-ink",
    bubble: "border-stage-reading-edge text-stage-reading-ink",
  },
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
      {/* 顶栏和当前章节横幅一起吸顶；横幅跟着滑到的章节换标题和阶段色 */}
      <div ref={headerRef as Ref<HTMLDivElement>} className="sticky top-0 z-40">
        <TopBar onTap={showToast} />
        <div className="bg-surface/95 px-4 pb-3 pt-1 backdrop-blur-md">
          <div className="mx-auto max-w-md">
            <UnitBanner
              chapter={chapters[activeChapter]}
              index={activeChapter}
              onBook={() => showToast(`演示页面：这里会打开「${chapters[activeChapter].title}」对照表`)}
            />
          </div>
        </div>
      </div>

      <div className="relative mx-auto w-full max-w-md">
        <CoinnyFileProvider>
          <main className="px-4 pb-44">
            {chapters.map((ch, ci) => (
              <section
                key={ch.id}
                ref={(el) => {
                  sectionRefs.current[ci] = el;
                }}
              >
                <ChapterDivider chapter={ch} index={ci} />
                <div className="relative pb-2">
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

function TopBar({ onTap }: { onTap: (text: string) => void }) {
  const pills = [
    { key: "streak", icon: <FlameIcon size={15} />, iconClass: "text-map-orange", value: stats.streakDays, tip: `已连续学习 ${stats.streakDays} 天` },
    { key: "mastered", icon: <StarIcon size={15} />, iconClass: "text-tertiary-fixed-dim", value: stats.mastered, tip: `已掌握 ${stats.mastered} 个词条` },
    { key: "due", icon: <BoltIcon size={15} />, iconClass: "text-map-due", value: stats.dueToday, tip: `今天有 ${stats.dueToday} 条到期复习` },
  ];
  return (
    <header className="w-full bg-surface/95 backdrop-blur-md">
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
        </div>
      </div>
    </header>
  );
}

/** 吸顶的当前章节横幅：阶段色面板，左边章节名，右边对照表按钮（多邻国的单元横幅）。 */
function UnitBanner({ chapter, index, onBook }: { chapter: Chapter; index: number; onBook: () => void }) {
  const look = stageLook[chapter.stageId];
  const state = chapterState(index);
  return (
    <div className={`flex overflow-hidden rounded-2xl shadow-edge transition-colors duration-300 ${look.banner}`}>
      <div className="min-w-0 flex-1 px-4 py-3">
        <p className="flex items-center gap-1 text-[12px] font-extrabold tracking-[0.12em] opacity-75">
          {state === "locked" && <LockIcon size={12} />}
          {chapter.stage} · 第 {index + 1} 章 · 已学 {lessonsDone(index)}/{lessonsOf(chapter).length}
        </p>
        <p className="mt-0.5 truncate text-[21px] font-extrabold leading-tight">{chapter.title}</p>
      </div>
      <button
        type="button"
        aria-label={`查看「${chapter.title}」对照表`}
        onClick={onBook}
        className="flex w-16 shrink-0 items-center justify-center border-l-2 border-black/10 transition-colors hover:bg-black/5"
      >
        <NotebookIcon size={24} />
      </button>
    </div>
  );
}

/** 章节之间的分隔线；进入新阶段时多一行阶段名。第一章的信息已经在吸顶横幅里。 */
function ChapterDivider({ chapter, index }: { chapter: Chapter; index: number }) {
  if (index === 0) return <div className="h-6" />;
  const newStage = chapters[index - 1].stageId !== chapter.stageId;
  const look = stageLook[chapter.stageId];
  return (
    <div className="flex items-center gap-3 px-1 pb-6 pt-10">
      <div className={`flex-1 border-t-2 ${look.divider}`} />
      <div className="text-center">
        {newStage && (
          <p className={`text-[12px] font-extrabold tracking-[0.18em] ${look.ink} opacity-70`}>
            {chapter.stage} · {chapter.stageTitle}
          </p>
        )}
        <p className="text-[15px] font-extrabold text-on-surface-variant/70">
          第 {index + 1} 章 · {chapter.title}
        </p>
      </div>
      <div className={`flex-1 border-t-2 ${look.divider}`} />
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
    <div className={`relative flex justify-center ${isCurrent ? "pb-8 pt-14" : "pb-6"} ${open ? "z-30" : "z-10"}`}>
      <div ref={currentRef} className="relative flex flex-col items-center" style={{ transform: `translateX(${offset}px)` }}>
        {isCurrent && <Mascot side={offset >= 0 ? "left" : "right"} onTap={onMascot} />}
        {isCurrent && !open && <StartBubble stage={chapter.stageId} />}
        <Node node={node} look={look} stage={chapter.stageId} open={open} onClick={onToggle} />
        {open && (
          <Popover chapter={chapter} node={node} nodeIndex={nodeIndex} look={look} offset={offset} onToast={onToast} />
        )}
      </div>
    </div>
  );
}

/** 当前课上方的「开始」气泡，和多邻国一样一眼就能找到下一步点哪。 */
function StartBubble({ stage }: { stage: StageId }) {
  return (
    <div className="pointer-events-none absolute bottom-full left-1/2 z-10 mb-1.5 -translate-x-1/2">
      <div
        className={`${styles.startBubble} relative whitespace-nowrap rounded-xl border-2 bg-white px-3 py-1 text-[15px] font-extrabold tracking-wide shadow-edge-xs ${stageLook[stage].bubble}`}
      >
        开始
        <span className="absolute left-1/2 top-full -ml-[6px] -mt-[5px] h-3 w-3 rotate-45 border-b-2 border-r-2 border-inherit bg-white" />
      </div>
    </div>
  );
}

function statusLabel(look: NodeLook) {
  return look === "done" ? "已完成" : look === "current" ? "当前" : look === "next" ? "即将解锁" : "未解锁";
}

/** 不跟阶段走的节点样式：奖杯、下一课、锁住、宝箱。学完和当前的节点用 stageLook。 */
const nodeLook = {
  trophyDone: "bg-map-gold border-map-gold-edge text-white tactile-edge-map-gold-edge tactile-depth-6",
  next: "bg-white border-outline-variant text-primary tactile-edge-outline tactile-depth-3",
  locked: "bg-map-locked border-white/60 text-outline tactile-edge-map-locked-edge tactile-depth-6",
  chestOpen: "bg-map-orange border-white/40 text-white tactile-edge-map-orange-edge tactile-depth-6",
};

function Node({
  node,
  look,
  stage,
  open,
  onClick,
}: {
  node: PathNode;
  look: NodeLook;
  stage: StageId;
  open: boolean;
  onClick: () => void;
}) {
  const tone = stageLook[stage];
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
          className={`${styles.pulseRing} pointer-events-none absolute h-28 w-28 rounded-full ${tone.pulse}`}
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
            className={tone.ring}
          />
        </svg>
        <button
          {...common}
          className={`tactile relative flex h-[72px] w-[72px] items-center justify-center rounded-full border-4 ${tone.current}`}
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
        className={`tactile flex h-16 w-16 items-center justify-center rounded-full border-2 ${trophy ? nodeLook.trophyDone : tone.done}`}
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
        <CoinnyRive size={104} mood="greet" />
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

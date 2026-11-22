"use client";

import Link from "next/link";
import {
  useCallback,
  useEffect,
  useRef,
  useState,
  type ComponentType,
  type CSSProperties,
  type Ref,
} from "react";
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
  type Tone,
} from "./data";
import {
  ArrowDownIcon,
  BookIcon,
  BoltIcon,
  CalendarIcon,
  CheckIcon,
  ChestArt,
  ClockIcon,
  CoinIcon,
  CompassIcon,
  FlameIcon,
  HandIcon,
  MapIcon,
  NotebookIcon,
  PencilIcon,
  ReviewIcon,
  StarIcon,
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

const LOCKED = { face: "#E5E5E5", shadow: "#AFAFAF", ink: "#AFAFAF" };
const GOLD = { face: "#FFC800", shadow: "#D98200", ink: "#FFFFFF" };

const coinnyLines = [
  "子丑寅卯辰巳午未申酉戌亥，一口气背完！",
  "答错没关系，错题过几天会再出现。",
  "每天一组，比一次背完记得牢。",
  "我是铜钱，摇卦也要靠我。",
];

type Jump = "up" | "down" | null;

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

  // 顶部横幅跟着滑到的章节换；当前课滑出屏幕时出现回到当前课的按钮。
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

  const chapter = chapters[activeChapter];
  const tone = chapter.tone;

  return (
    <div
      className={`${styles.page} min-h-screen select-none text-[#1c1c15]`}
      style={{ backgroundColor: tone.wash }}
    >
      <div className="relative mx-auto min-h-screen w-full max-w-md">
        <header
          ref={headerRef}
          className="sticky top-0 z-40 px-4 pb-3 pt-3"
          style={{ backgroundColor: tone.wash, transition: "background-color 450ms ease" }}
        >
          <StatsBar onTap={showToast} />
          <UnitBanner chapter={chapter} index={activeChapter} onTap={showToast} />
        </header>

        <CoinnyFileProvider>
          <main className="px-4 pb-40">
            {chapters.map((ch, ci) => (
              <section
                key={ch.id}
                ref={(el) => {
                  sectionRefs.current[ci] = el;
                }}
              >
                <ChapterDivider chapter={ch} index={ci} />
                <div className="relative">
                  {ch.nodes.map((node, ni) => {
                    const status = nodeStatus(ci, ni);
                    return (
                      <PathRow
                        key={node.id}
                        chapter={ch}
                        chapterIndex={ci}
                        node={node}
                        nodeIndex={ni}
                        status={status}
                        open={openNode === node.id}
                        onToggle={() => setOpenNode((cur) => (cur === node.id ? null : node.id))}
                        onStart={(text) => {
                          setOpenNode(null);
                          showToast(text);
                        }}
                        currentRef={status === "current" ? currentNodeRef : undefined}
                      />
                    );
                  })}
                  <Mascot
                    chapterIndex={ci}
                    isCurrent={ci === progress.chapterIndex}
                    onTap={() => showToast(coinnyLines[Math.floor(Math.random() * coinnyLines.length)])}
                  />
                </div>
              </section>
            ))}
            <p className="pt-12 text-center text-[13px] font-bold text-black/30">更多章节整理中</p>
          </main>
        </CoinnyFileProvider>

        {openNode && (
          <div className="fixed inset-0 z-20" aria-hidden="true" onClick={() => setOpenNode(null)} />
        )}

        {jump && (
          <div className="pointer-events-none fixed inset-x-0 bottom-[92px] z-30">
            <div className="mx-auto flex max-w-md justify-end px-4">
              <button
                type="button"
                aria-label={jump === "up" ? "回到当前课程（向上）" : "回到当前课程（向下）"}
                onClick={() => scrollToCurrent("smooth")}
                className="pointer-events-auto flex h-14 w-14 items-center justify-center rounded-2xl border-2 border-[#E5E5E5] bg-white shadow-[0_4px_0_#E5E5E5] transition-transform active:translate-y-1 active:shadow-none"
                style={{ color: chapters[progress.chapterIndex].tone.node }}
              >
                <span style={{ transform: jump === "up" ? "rotate(180deg)" : undefined }}>
                  <ArrowDownIcon size={26} />
                </span>
              </button>
            </div>
          </div>
        )}

        <BottomNav tone={tone} onTap={showToast} />
      </div>

      {toast && (
        <div
          key={toast.id}
          role="status"
          className={`${styles.toast} fixed left-1/2 top-4 z-50 max-w-[86vw] rounded-2xl border-2 border-[#7b4e2d] bg-[#fffdf7] px-4 py-2.5 text-center text-[14px] font-bold leading-snug text-[#603718] shadow-[0_4px_0_#7b4e2d]`}
        >
          {toast.text}
        </div>
      )}
    </div>
  );
}

function StatsBar({ onTap }: { onTap: (text: string) => void }) {
  const items = [
    {
      key: "course",
      icon: <CoinIcon size={26} />,
      value: "爻爻爻",
      color: "#603718",
      tip: `六爻入门速记 · 共 ${chapters.length} 章`,
    },
    {
      key: "streak",
      icon: <FlameIcon size={24} />,
      value: stats.streakDays,
      color: "#FF9600",
      tip: `已连续学习 ${stats.streakDays} 天`,
    },
    {
      key: "mastered",
      icon: <StarIcon size={24} />,
      value: stats.mastered,
      color: "#FFC200",
      tip: `已掌握 ${stats.mastered} 个词条`,
    },
    {
      key: "due",
      icon: <BoltIcon size={24} />,
      value: stats.dueToday,
      color: "#1CB0F6",
      tip: `今天有 ${stats.dueToday} 条到期复习`,
    },
  ];
  return (
    <div className="flex h-10 items-center justify-between">
      {items.map((item) => (
        <button
          key={item.key}
          type="button"
          aria-label={item.tip}
          onClick={() => onTap(item.tip)}
          className="flex items-center gap-1.5 rounded-xl px-2 py-1 text-[17px] font-extrabold transition-colors hover:bg-black/5"
          style={{ color: item.color }}
        >
          {item.icon}
          <span>{item.value}</span>
        </button>
      ))}
    </div>
  );
}

function UnitBanner({
  chapter,
  index,
  onTap,
}: {
  chapter: Chapter;
  index: number;
  onTap: (text: string) => void;
}) {
  const { tone } = chapter;
  return (
    <div
      className="mt-2 flex overflow-hidden rounded-2xl"
      style={{
        backgroundColor: tone.banner,
        color: tone.onBanner,
        boxShadow: `0 4px 0 ${tone.nodeShadow}`,
        transition: "background-color 300ms ease, box-shadow 300ms ease",
      }}
    >
      <button
        type="button"
        onClick={() => onTap(`口诀：${chapter.summary}`)}
        className="min-w-0 flex-1 px-4 py-3 text-left"
      >
        <p className="text-[13px] font-extrabold tracking-[0.12em] opacity-80">
          {chapter.stage} · 第 {index + 1} 章
        </p>
        <p className="mt-0.5 truncate text-[21px] font-extrabold leading-tight">{chapter.title}</p>
      </button>
      <button
        type="button"
        aria-label={`查看「${chapter.title}」对照表`}
        onClick={() => onTap(`演示页面：这里会打开「${chapter.title}」对照表`)}
        className="flex w-16 shrink-0 items-center justify-center border-l-2 transition-colors hover:bg-black/5"
        style={{ borderColor: `${tone.nodeShadow}55` }}
      >
        <NotebookIcon size={26} />
      </button>
    </div>
  );
}

function ChapterDivider({ chapter, index }: { chapter: Chapter; index: number }) {
  // 第一章的标题已经在顶部横幅里，不再重复。
  if (index === 0) return <div className="h-8" />;
  const newStage = chapters[index - 1].stage !== chapter.stage;
  return (
    <div className="flex items-center gap-3 px-1 pb-8 pt-14">
      <div className="h-[2px] flex-1 rounded-full bg-black/10" />
      <div className="text-center">
        {newStage && (
          <p className="text-[12px] font-extrabold tracking-[0.18em] text-black/35">
            {chapter.stage} · {chapter.stageTitle}
          </p>
        )}
        <p className="text-[16px] font-extrabold text-black/45">
          第 {index + 1} 章 · {chapter.title}
        </p>
      </div>
      <div className="h-[2px] flex-1 rounded-full bg-black/10" />
    </div>
  );
}

function nodeColors(kind: NodeKind, status: NodeStatus, tone: Tone) {
  if (status === "locked") return LOCKED;
  if (kind === "trophy") return GOLD;
  return { face: tone.node, shadow: tone.nodeShadow, ink: tone.onBanner };
}

function PathRow({
  chapter,
  chapterIndex,
  node,
  nodeIndex,
  status,
  open,
  onToggle,
  onStart,
  currentRef,
}: {
  chapter: Chapter;
  chapterIndex: number;
  node: PathNode;
  nodeIndex: number;
  status: NodeStatus;
  open: boolean;
  onToggle: () => void;
  onStart: (text: string) => void;
  currentRef?: Ref<HTMLDivElement>;
}) {
  const offset = nodeOffset(chapterIndex, nodeIndex);
  const isCurrent = status === "current";
  return (
    <div
      className={`relative flex h-[92px] justify-center ${isCurrent ? "mt-10" : ""} ${open ? "z-30" : "z-10"}`}
    >
      <div ref={currentRef} className="relative h-[70px]" style={{ transform: `translateX(${offset}px)` }}>
        {isCurrent && <StartBubble color={chapter.tone.node} />}
        {isCurrent && <ProgressRing color={chapter.tone.node} ratio={progress.lessonRatio} />}
        {node.kind === "chest" ? (
          <button
            type="button"
            aria-label={`宝箱（${statusLabel(status)}）`}
            aria-expanded={open}
            onClick={onToggle}
            className="relative block transition-transform hover:scale-105 active:scale-95"
          >
            <ChestArt open={status === "done"} locked={status === "locked"} />
          </button>
        ) : (
          <NodeButton node={node} status={status} tone={chapter.tone} open={open} onClick={onToggle} />
        )}
        {open && (
          <Popover chapter={chapter} node={node} nodeIndex={nodeIndex} status={status} offset={offset} onStart={onStart} />
        )}
      </div>
    </div>
  );
}

function statusLabel(status: NodeStatus) {
  return status === "done" ? "已完成" : status === "current" ? "当前" : "未解锁";
}

function NodeButton({
  node,
  status,
  tone,
  open,
  onClick,
}: {
  node: PathNode;
  status: NodeStatus;
  tone: Tone;
  open: boolean;
  onClick: () => void;
}) {
  const colors = nodeColors(node.kind, status, tone);
  const showCheck = status === "done" && node.kind !== "trophy";
  const Icon = node.kind === "chest" ? StarIcon : kindIcon[node.kind];
  return (
    <button
      type="button"
      aria-label={`${node.title}（${statusLabel(status)}）`}
      aria-expanded={open}
      onClick={onClick}
      className={`${styles.node} relative flex h-[62px] w-[70px] items-center justify-center rounded-[50%]`}
      style={{ backgroundColor: colors.face, color: colors.ink, "--node-shadow": colors.shadow } as CSSProperties}
    >
      <span className="pointer-events-none absolute left-[14%] top-[9%] h-[34%] w-[72%] rounded-[50%] bg-white/20" />
      <span className="relative">{showCheck ? <CheckIcon size={30} /> : <Icon size={30} />}</span>
    </button>
  );
}

function StartBubble({ color }: { color: string }) {
  return (
    <div
      className={`${styles.bubble} pointer-events-none absolute bottom-full left-1/2 z-10 mb-5 whitespace-nowrap rounded-xl border-2 border-[#E5E5E5] bg-white px-3 py-1.5 text-[15px] font-extrabold`}
      style={{ color }}
    >
      开始
      <span className="absolute left-1/2 top-full -mt-[6px] ml-[-6px] h-3 w-3 rotate-45 border-b-2 border-r-2 border-[#E5E5E5] bg-white" />
    </div>
  );
}

function ProgressRing({ color, ratio }: { color: string; ratio: number }) {
  return (
    <svg
      className="pointer-events-none absolute left-[-13px] top-[-12px]"
      width="96"
      height="92"
      viewBox="0 0 96 92"
      aria-hidden="true"
    >
      <ellipse cx="48" cy="46" rx="44" ry="41" fill="none" stroke="rgba(0,0,0,0.08)" strokeWidth="7" />
      <ellipse
        cx="48"
        cy="46"
        rx="44"
        ry="41"
        fill="none"
        stroke={color}
        strokeWidth="7"
        strokeLinecap="round"
        pathLength={100}
        strokeDasharray={`${ratio * 100} 100`}
        transform="rotate(-90 48 46)"
      />
    </svg>
  );
}

function Popover({
  chapter,
  node,
  nodeIndex,
  status,
  offset,
  onStart,
}: {
  chapter: Chapter;
  node: PathNode;
  nodeIndex: number;
  status: NodeStatus;
  offset: number;
  onStart: (text: string) => void;
}) {
  const width = 264;
  // 节点偏到两侧时把气泡往回拉一点，免得在窄屏上出界；小三角仍对准节点。
  const shift = -offset * 0.6;
  const locked = status === "locked";
  const { tone } = chapter;
  const isLesson = node.kind !== "chest" && node.kind !== "trophy";
  const { index, total } = lessonNumber(chapter, nodeIndex);

  let title = node.title;
  let detail = "";
  let action = "";
  if (isLesson) {
    title = `${chapter.title} · ${node.title}`;
    if (status === "done") [detail, action] = ["已完成，可以随时复习", "复习 +5 经验"];
    else if (status === "current") [detail, action] = [`第 ${index} 课，共 ${total} 课`, "开始 +10 经验"];
    else [detail, action] = ["先完成前面的课程，才能解锁", "未解锁"];
  } else if (node.kind === "chest") {
    if (status === "done") [detail, action] = ["宝箱已打开，获得 20 枚铜钱", "已领取"];
    else if (status === "current") [detail, action] = ["学到这里了，打开看看", "打开宝箱"];
    else [detail, action] = ["学完前面的课程就能打开", "未解锁"];
  } else {
    title = `${chapter.title} · 通关`;
    if (status === "done") [detail, action] = ["本章已通关，可以做一次综合复习", "复习本章"];
    else [detail, action] = ["学完本章所有课程后通关", "未解锁"];
  }

  const disabled = locked || (node.kind === "chest" && status === "done");
  const bg = locked ? "#F7F7F7" : tone.node;
  const actionStyle = {
    backgroundColor: locked ? "#E5E5E5" : "#FFFFFF",
    color: locked ? "#AFAFAF" : tone.node === "#FFC200" ? "#A86400" : tone.node,
  };

  return (
    <div
      className={`${styles.popover} absolute top-full z-30 mt-4`}
      style={{ width, left: `calc(50% - ${width / 2}px + ${shift}px)` }}
      onClick={(e) => e.stopPropagation()}
    >
      <span
        className="absolute -top-[7px] h-4 w-4 rotate-45 rounded-[3px]"
        style={{
          left: width / 2 - shift - 8,
          backgroundColor: bg,
          borderLeft: locked ? "2px solid #E5E5E5" : undefined,
          borderTop: locked ? "2px solid #E5E5E5" : undefined,
        }}
      />
      <div
        className="relative rounded-2xl p-4"
        style={{
          backgroundColor: bg,
          color: locked ? "#AFAFAF" : tone.onBanner,
          border: locked ? "2px solid #E5E5E5" : undefined,
        }}
      >
        <p className="text-[17px] font-extrabold leading-snug" style={{ color: locked ? "#777" : undefined }}>
          {title}
        </p>
        <p className="mt-1 text-[14px] font-semibold opacity-90">{detail}</p>
        {isLesson && status === "current" ? (
          // 只有当前这一课接了真正的做题页，其他节点仍然只弹提示。
          <Link
            href="/chapter-map/lesson"
            className="mt-3 block w-full rounded-xl py-2.5 text-center text-[15px] font-extrabold transition-transform active:translate-y-1"
            style={{ ...actionStyle, boxShadow: "0 4px 0 rgba(0,0,0,0.15)" }}
          >
            {action}
          </Link>
        ) : (
          <button
            type="button"
            disabled={disabled}
            onClick={() => onStart(`演示页面：这里会进入「${title}」`)}
            className="mt-3 w-full rounded-xl py-2.5 text-[15px] font-extrabold transition-transform enabled:active:translate-y-1 disabled:cursor-not-allowed"
            style={{
              ...actionStyle,
              boxShadow: locked ? "none" : "0 4px 0 rgba(0,0,0,0.15)",
              opacity: disabled && !locked ? 0.75 : 1,
            }}
          >
            {action}
          </button>
        )}
      </div>
    </div>
  );
}

function Mascot({
  chapterIndex,
  isCurrent,
  onTap,
}: {
  chapterIndex: number;
  isCurrent: boolean;
  onTap: () => void;
}) {
  // 路径在第 1–3 个节点偏向一侧，Coinny 站在另一侧的空位上。
  const pathGoesRight = chapterIndex % 2 === 0;
  const side: CSSProperties = pathGoesRight
    ? { left: "max(0px, calc(50% - 172px))" }
    : { left: "min(calc(100% - 120px), calc(50% + 52px))" };
  return (
    <div className="pointer-events-none absolute z-10" style={{ ...side, top: isCurrent ? 240 : 70, width: 120 }}>
      {isCurrent && (
        <div className="absolute -top-12 left-1/2 w-max max-w-[150px] -translate-x-1/2 rounded-2xl border-2 border-[#7b4e2d] bg-[#fffdf7] px-3 py-1.5 text-center text-[13px] font-bold leading-snug text-[#603718] shadow-[0_3px_0_#7b4e2d]">
          今天把时辰背熟！
          <span className="absolute left-1/2 top-full -mt-[5px] ml-[-5px] h-2.5 w-2.5 rotate-45 border-b-2 border-r-2 border-[#7b4e2d] bg-[#fffdf7]" />
        </div>
      )}
      <button
        type="button"
        aria-label="Coinny"
        onClick={onTap}
        className="pointer-events-auto relative block w-full"
      >
        <CoinnyRive size={120} autoReplay={isCurrent} />
        <div className="mx-auto -mt-3 h-3 w-16 rounded-[50%] bg-black opacity-[0.18]" />
      </button>
    </div>
  );
}

function BottomNav({ tone, onTap }: { tone: Tone; onTap: (text: string) => void }) {
  const tabs = [
    { label: "今日", Icon: CalendarIcon },
    { label: "章节", Icon: MapIcon },
    { label: "我的", Icon: UserIcon },
  ];
  return (
    <nav className="fixed inset-x-0 bottom-0 z-40 border-t-2 border-black/5 bg-[#fffdf7]/95 backdrop-blur">
      <div className="mx-auto flex max-w-md items-center justify-around px-4 pb-[max(10px,env(safe-area-inset-bottom))] pt-2.5">
        {tabs.map(({ label, Icon }) => {
          const active = label === "章节";
          return (
            <button
              key={label}
              type="button"
              aria-current={active ? "page" : undefined}
              onClick={() => !active && onTap(`演示页面：这里会切到「${label}」`)}
              className="flex w-20 flex-col items-center gap-0.5 rounded-2xl border-2 py-1.5 text-[12px] font-extrabold transition-colors"
              style={
                active
                  ? { borderColor: tone.node, backgroundColor: tone.wash, color: tone.nodeShadow }
                  : { borderColor: "transparent", color: "#AFAFAF" }
              }
            >
              <Icon size={24} />
              {label}
            </button>
          );
        })}
      </div>
    </nav>
  );
}

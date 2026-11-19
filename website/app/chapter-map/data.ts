// 关卡地图的演示数据。章节顺序、阶段划分和配色与 App 的 lib/data/chapters.dart、
// lib/screens/chapters_screen.dart 保持一致；进度是写死的示例。

export type NodeKind =
  | "star"
  | "book"
  | "compass"
  | "clock"
  | "hand"
  | "pencil"
  | "review"
  | "chest"
  | "trophy";

export type NodeStatus = "done" | "current" | "locked";

export type PathNode = {
  id: string;
  title: string;
  kind: NodeKind;
};

export type Tone = {
  wash: string;
  banner: string;
  onBanner: string;
  node: string;
  nodeShadow: string;
};

export type Chapter = {
  id: string;
  title: string;
  summary: string;
  stage: string;
  stageTitle: string;
  tone: Tone;
  nodes: PathNode[];
};

const tones: Tone[] = [
  { wash: "#E7F6EA", banner: "#58CC02", onBanner: "#FFFFFF", node: "#58CC02", nodeShadow: "#3D8C00" },
  { wash: "#E4F4F2", banner: "#1CB0A6", onBanner: "#FFFFFF", node: "#1CB0A6", nodeShadow: "#147A73" },
  { wash: "#E8F3E4", banner: "#7AC70C", onBanner: "#FFFFFF", node: "#7AC70C", nodeShadow: "#538605" },
  { wash: "#E3F1EC", banner: "#2E8B6E", onBanner: "#FFFFFF", node: "#2E8B6E", nodeShadow: "#1E5E4A" },
  { wash: "#E6F0E8", banner: "#4B7A4E", onBanner: "#FFFFFF", node: "#4B7A4E", nodeShadow: "#335536" },
  { wash: "#FFF4DC", banner: "#FFC200", onBanner: "#5C3A00", node: "#FFC200", nodeShadow: "#D98200" },
  { wash: "#FFF0E0", banner: "#FF9600", onBanner: "#FFFFFF", node: "#FF9600", nodeShadow: "#A85400" },
  { wash: "#FFECE6", banner: "#FA7315", onBanner: "#FFFFFF", node: "#FA7315", nodeShadow: "#B04E08" },
  { wash: "#FBEAF3", banner: "#CE82FF", onBanner: "#FFFFFF", node: "#CE82FF", nodeShadow: "#9B4FD4" },
  { wash: "#E8EEFB", banner: "#1CB0F6", onBanner: "#FFFFFF", node: "#1CB0F6", nodeShadow: "#0E78B0" },
  { wash: "#E6F2FB", banner: "#2B70C9", onBanner: "#FFFFFF", node: "#2B70C9", nodeShadow: "#1B4C8A" },
  { wash: "#FBEDE4", banner: "#C45C26", onBanner: "#FFFFFF", node: "#C45C26", nodeShadow: "#8A3B14" },
  { wash: "#F4E8F6", banner: "#7B4B94", onBanner: "#FFFFFF", node: "#7B4B94", nodeShadow: "#542F66" },
];

type LessonSpec = [title: string, kind: NodeKind];

/** 课程中间插一个宝箱，末尾放本章奖杯，和多邻国的单元节奏一致。 */
function buildNodes(chapterId: string, lessons: LessonSpec[]): PathNode[] {
  const nodes: PathNode[] = lessons.map(([title, kind], i) => ({
    id: `${chapterId}-${i}`,
    title,
    kind,
  }));
  const chestAt = Math.ceil(nodes.length / 2);
  nodes.splice(chestAt, 0, { id: `${chapterId}-chest`, title: "宝箱", kind: "chest" });
  nodes.push({ id: `${chapterId}-trophy`, title: "本章通关", kind: "trophy" });
  return nodes;
}

const stages = {
  symbols: { stage: "阶段一", stageTitle: "符号基础" },
  casting: { stage: "阶段二", stageTitle: "起卦装盘" },
  reading: { stage: "阶段三", stageTitle: "断卦实战" },
} as const;

const specs: {
  id: string;
  title: string;
  summary: string;
  stage: keyof typeof stages;
  lessons: LessonSpec[];
}[] = [
  {
    id: "wuxing_shengke",
    title: "五行生克",
    summary: "木生火，火生土，土生金，金生水，水生木。",
    stage: "symbols",
    lessons: [
      ["口诀", "star"],
      ["五行相生", "book"],
      ["五行相克", "pencil"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "tiangan",
    title: "天干",
    summary: "甲乙东方木，丙丁南方火，戊己中央土，庚辛西方金，壬癸北方水。",
    stage: "symbols",
    lessons: [
      ["口诀", "star"],
      ["五行阴阳", "book"],
      ["方位季节", "compass"],
      ["月份时辰", "clock"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "dizhi",
    title: "地支",
    summary: "寅卯木，巳午火，申酉金，亥子水，辰戌丑未土。",
    stage: "symbols",
    lessons: [
      ["口诀", "star"],
      ["五行阴阳", "book"],
      ["方位季节", "compass"],
      ["月份时辰", "clock"],
      ["指诀顺数", "hand"],
      ["指诀逆数", "hand"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "xingchonghehai",
    title: "刑冲合害",
    summary: "六合六对，三合四局，另有三刑、自刑、六冲、六害、相破。",
    stage: "symbols",
    lessons: [
      ["口诀", "star"],
      ["六合", "book"],
      ["三合", "book"],
      ["三刑自刑", "pencil"],
      ["六冲", "pencil"],
      ["六害相破", "pencil"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "changsheng",
    title: "十二长生",
    summary: "看日支的五行，从该五行的长生起点沿地支顺数到爻支。",
    stage: "symbols",
    lessons: [
      ["口诀", "star"],
      ["阶段顺序", "book"],
      ["长生起点", "compass"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "yaogua",
    title: "摇卦方法",
    summary: "背面为阳，字面为阴。三背老阳，两背一字少阴，一背两字少阳，三字老阴。",
    stage: "casting",
    lessons: [
      ["口诀", "star"],
      ["铜钱结果", "book"],
      ["装爻顺序", "pencil"],
    ],
  },
  {
    id: "kongwang",
    title: "算空亡",
    summary: "从日干倒着数到甲，日支退同样的位数得到旬首，再往回数两位。",
    stage: "casting",
    lessons: [
      ["口诀", "star"],
      ["旬空", "pencil"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "gua64",
    title: "六十四卦",
    summary: "卦象两个字，前一个是上卦，后一个是下卦。",
    stage: "casting",
    lessons: [
      ["口诀", "star"],
      ["卦名到卦象", "book"],
      ["卦象到卦名", "pencil"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "guagong",
    title: "寻找卦宫",
    summary: "八宫顺序是乾、坤、震、巽、坎、离、艮、兑。",
    stage: "casting",
    lessons: [
      ["口诀", "star"],
      ["八宫卦序", "book"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "shiying",
    title: "寻世应",
    summary: "先看卦在本宫里排第几，再按世次定世爻，应爻隔两位。",
    stage: "casting",
    lessons: [
      ["口诀", "star"],
      ["定世爻", "pencil"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "liuqin",
    title: "寻六亲",
    summary: "以卦宫五行为我，看爻五行和宫五行的生克。",
    stage: "casting",
    lessons: [
      ["口诀", "star"],
      ["排六亲", "pencil"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "yongshen",
    title: "定用神",
    summary: "先看所测之事，再取对应的六亲；测自己取世爻。",
    stage: "reading",
    lessons: [
      ["口诀", "star"],
      ["取用神", "pencil"],
      ["综合复习", "review"],
    ],
  },
  {
    id: "wangxiang",
    title: "判断旺相",
    summary: "以月令五行为我，看爻五行和月令的生克。",
    stage: "reading",
    lessons: [
      ["口诀", "star"],
      ["旺相休囚死", "pencil"],
      ["综合复习", "review"],
    ],
  },
];

export const chapters: Chapter[] = specs.map((spec, i) => ({
  id: spec.id,
  title: spec.title,
  summary: spec.summary,
  ...stages[spec.stage],
  tone: tones[i % tones.length],
  nodes: buildNodes(spec.id, spec.lessons),
}));

/** 示例进度：前两章学完，地支学到「月份时辰」。 */
export const progress = {
  chapterIndex: 2,
  nodeIndex: 3,
  /** 当前这一课已做完的比例，画在节点外圈。 */
  lessonRatio: 0.4,
};

export const stats = {
  streakDays: 4,
  mastered: 54,
  dueToday: 12,
};

export function nodeStatus(chapterIndex: number, nodeIndex: number): NodeStatus {
  if (chapterIndex < progress.chapterIndex) return "done";
  if (chapterIndex > progress.chapterIndex) return "locked";
  if (nodeIndex < progress.nodeIndex) return "done";
  if (nodeIndex === progress.nodeIndex) return "current";
  return "locked";
}

/** 每章内的 S 形偏移（px），奇数章镜像，和多邻国路径一样左右摆动。 */
const zigzag = [0, 44, 70, 44, 0, -44, -70, -44];

export function nodeOffset(chapterIndex: number, nodeIndex: number): number {
  const sign = chapterIndex % 2 === 0 ? 1 : -1;
  return zigzag[nodeIndex % zigzag.length] * sign;
}

/** 本章的「第几课」只数课程，不数宝箱和奖杯。 */
export function lessonNumber(chapter: Chapter, nodeIndex: number) {
  const lessons = chapter.nodes.filter((n) => n.kind !== "chest" && n.kind !== "trophy");
  const node = chapter.nodes[nodeIndex];
  return {
    index: lessons.findIndex((n) => n.id === node.id) + 1,
    total: lessons.length,
  };
}

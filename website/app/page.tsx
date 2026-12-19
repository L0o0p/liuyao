import Image from "next/image";
import Link from "next/link";
import { DownloadButtons } from "./components/download-buttons";
import { LiveDemoPhone } from "./components/live-demo-phone";
import {
  MinePhone,
  QuizPhone,
  ResultPhone,
  StreakPhone,
} from "./components/phones";
import { WuXingDiagram } from "./components/wuxing";
import { siteConfig } from "./siteConfig";

const tiles = [
  { char: "甲", meta: "阳木", tone: "bg-[#bbf7d0] text-[#14532d]" },
  { char: "丙", meta: "阳火", tone: "bg-[#fecaca] text-[#991b1b]" },
  { char: "戊", meta: "阳土", tone: "bg-[#fed7aa] text-[#7c2d12]" },
  { char: "庚", meta: "阳金", tone: "bg-[#fef08a] text-[#854d0e]" },
  { char: "壬", meta: "阳水", tone: "bg-[#bfdbfe] text-[#1e3a8a]" },
  { char: "寅", meta: "木", tone: "bg-[#bbf7d0] text-[#14532d]" },
  { char: "午", meta: "火", tone: "bg-[#fecaca] text-[#991b1b]" },
  { char: "申", meta: "金", tone: "bg-[#fef08a] text-[#854d0e]" },
  { char: "子", meta: "水", tone: "bg-[#bfdbfe] text-[#1e3a8a]" },
  { char: "乾", meta: "☰", tone: "bg-[#fef08a] text-[#854d0e]" },
  { char: "坎", meta: "☵", tone: "bg-[#bfdbfe] text-[#1e3a8a]" },
  { char: "离", meta: "☲", tone: "bg-[#fecaca] text-[#991b1b]" },
  { char: "六合", meta: "子丑", tone: "bg-[#fffdf7] text-[#603718]" },
  { char: "六冲", meta: "子午", tone: "bg-[#fffdf7] text-[#603718]" },
  { char: "长生", meta: "在亥", tone: "bg-[#cdebc5] text-[#234221]" },
  { char: "木生", meta: "火", tone: "bg-[#bbf7d0] text-[#14532d]" },
];

const zodiacCards = [
  { branch: "子", animal: "鼠", element: "水", src: "/zodiac/zi-rat.webp" },
  { branch: "丑", animal: "牛", element: "土", src: "/zodiac/chou-ox.webp" },
  { branch: "寅", animal: "虎", element: "木", src: "/zodiac/yin-tiger.webp" },
  { branch: "卯", animal: "兔", element: "木", src: "/zodiac/mao-rabbit.webp" },
  { branch: "辰", animal: "龙", element: "土", src: "/zodiac/chen-dragon.webp" },
  { branch: "巳", animal: "蛇", element: "火", src: "/zodiac/si-snake.webp" },
  { branch: "午", animal: "马", element: "火", src: "/zodiac/wu-horse.webp" },
  { branch: "未", animal: "羊", element: "土", src: "/zodiac/wei-goat.webp" },
  { branch: "申", animal: "猴", element: "金", src: "/zodiac/shen-monkey.webp" },
  { branch: "酉", animal: "鸡", element: "金", src: "/zodiac/you-rooster.webp" },
  { branch: "戌", animal: "狗", element: "土", src: "/zodiac/xu-dog.webp" },
  { branch: "亥", animal: "猪", element: "水", src: "/zodiac/hai-pig.webp" },
];

const zodiacRowTop = [...zodiacCards.slice(0, 6), ...zodiacCards.slice(0, 6)];
const zodiacRowBottom = [...zodiacCards.slice(6), ...zodiacCards.slice(6)];

const highlights = [
  {
    title: "做题有手感",
    body: "每次点击、答对、答错都有轻轻的音效。连续答对会叠出连击，答错立刻给出正确答案和一句讲解。做题时随时能翻出本课的图来对照。",
    phone: <QuizPhone />,
  },
  {
    title: "每课都有结算",
    body: "一课做完，Coinny 跳起来庆祝，铜钱一枚枚飞进钱包。首次完成一课得 10 枚，全对再加 5 枚；学完整个单元、整个阶段还有额外奖励。",
    phone: <ResultPhone />,
  },
  {
    title: "连胜不怕断",
    body: "每天学一点，连胜天数就往上涨。用铜钱换连胜护身符，哪天实在没空会自动抵掉；刚断一两天，也能花铜钱补回来。",
    phone: <StreakPhone />,
  },
  {
    title: "我的：里程碑和薄弱点",
    body: "这里列出学完的单元，以及你最常答错的知识点，一键就能专门练这些。复习提醒时间、导入导出学习数据也在这里。",
    phone: <MinePhone />,
  },
];

const stages = [
  {
    title: "符号基础",
    tone: "border-stage-symbols-edge bg-stage-symbols-soft text-stage-symbols-ink",
    bar: "bg-stage-symbols",
    chapters: ["五行生克", "天干", "地支", "刑冲合害", "十二长生"],
  },
  {
    title: "起卦装盘",
    tone: "border-stage-casting-edge bg-stage-casting-soft text-stage-casting-ink",
    bar: "bg-stage-casting",
    chapters: ["摇卦方法", "算空亡", "六十四卦", "寻找卦宫", "寻世应", "寻六亲"],
  },
  {
    title: "断卦实战",
    tone: "border-stage-reading-edge bg-stage-reading-soft text-stage-reading-ink",
    bar: "bg-stage-reading",
    chapters: ["定用神", "判断旺相"],
  },
];

const notes = [
  {
    title: "14 个单元",
    body: "三个阶段、60 个关卡。每个单元最后一关是测验，把整个单元混在一起考。",
  },
  {
    title: "每次 10 题",
    body: "到期的复习切成小份，一次「温故」最多 10 题。离开几天回来，先做 5 道热身。",
  },
  {
    title: "间隔拉开",
    body: "答错很快再出现；答对且够快，间隔会拉长。没有到期的，也能随手练几题巩固。",
  },
];

const charts = [
  "五行相生 · 相克",
  "天干阴阳五行",
  "天干方位",
  "地支阴阳五行",
  "地支方位",
  "地支月份",
  "十二时段",
  "地支六合",
  "十二支掌心指诀",
];

const siteUrl = `https://${siteConfig.siteHost}`;
const storeUrl: string = siteConfig.appStoreUrl;
const apkUrl: string = siteConfig.apkDownloadUrl;

const jsonLd = {
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "WebSite",
      "@id": `${siteUrl}/#website`,
      name: siteConfig.appName,
      alternateName: [
        siteConfig.productName,
        `${siteConfig.appName}官网`,
        `${siteConfig.appName} App`,
      ],
      url: `${siteUrl}/`,
      inLanguage: "zh-CN",
    },
    {
      "@type": "MobileApplication",
      "@id": `${siteUrl}/#app`,
      name: siteConfig.appName,
      alternateName: siteConfig.productName,
      applicationCategory: "EducationalApplication",
      operatingSystem: "iOS, Android",
      url: `${siteUrl}/`,
      image: `${siteUrl}/liuyao-logo.png`,
      description: `${siteConfig.appName}（${siteConfig.productName}）把五行生克、天干地支、刑冲合害、十二长生和六十四卦排成三阶段关卡地图，先看图解再做题，配合铜钱与连胜激励记忆六爻基础。`,
      inLanguage: "zh-CN",
      author: {
        "@type": "Person",
        name: siteConfig.ownerName,
      },
      ...(storeUrl ? { installUrl: storeUrl } : {}),
      ...(apkUrl
        ? {
            downloadUrl: apkUrl.startsWith("http") ? apkUrl : `${siteUrl}${apkUrl}`,
          }
        : {}),
    },
  ],
};

export default function Home() {
  return (
    <main className="min-h-screen overflow-hidden text-[#1c1c15]">
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
      />
      <header className="fixed left-0 right-0 top-0 z-50 border-b border-[#7b4e2d]/15 bg-[#fdf9ee]/82 backdrop-blur-xl">
        <div className="mx-auto flex h-16 max-w-6xl items-center justify-between px-5 sm:px-8">
          <Link href="/" className="flex items-center gap-2">
            <Image
              src="/coinny-idle-poster.png"
              alt={`${siteConfig.appName}吉祥物 Coinny`}
              width={42}
              height={42}
              className="-ml-1 shrink-0"
              priority
            />
            <span className="text-sm font-extrabold tracking-[0.22em] text-[#603718]">
              {siteConfig.appName}
            </span>
          </Link>
          <nav className="hidden items-center gap-8 text-xs font-bold text-[#7a5a47] md:flex">
            <a href="#map" className="transition hover:text-[#603718]">
              地图
            </a>
            <a href="#charts" className="transition hover:text-[#603718]">
              图解
            </a>
            <a href="#features" className="transition hover:text-[#603718]">
              功能
            </a>
            <a href="#modules" className="transition hover:text-[#603718]">
              章节
            </a>
            <a href="#contact" className="transition hover:text-[#603718]">
              联系
            </a>
          </nav>
          <a href="#download" className="tactile-btn rounded-full px-5 py-2 text-xs font-extrabold">
            下载应用
          </a>
        </div>
      </header>

      <section
        id="download"
        className="relative flex min-h-[760px] items-center justify-center px-5 pb-24 pt-28 sm:min-h-[880px]"
      >
        <div className="pointer-events-none absolute inset-0 opacity-70" aria-hidden>
          <div className="absolute left-1/2 top-0 grid w-[1180px] -translate-x-1/2 -rotate-6 grid-cols-8 gap-3 sm:w-[1460px]">
            {[...tiles, ...tiles].map((tile, index) => (
              <div
                key={`${tile.char}-${index}`}
                className={`flex aspect-[4/5] flex-col items-center justify-center rounded-2xl border-2 border-[#7b4e2d] shadow-[0_4px_0_rgba(123,78,45,0.18)] ${tile.tone}`}
              >
                <span className="text-3xl font-extrabold">{tile.char}</span>
                <span className="mt-2 text-[11px] font-bold opacity-80">{tile.meta}</span>
              </div>
            ))}
          </div>
          <div className="absolute inset-0 bg-[radial-gradient(circle_at_50%_18%,rgba(254,203,77,0.28),transparent_26%),linear-gradient(180deg,rgba(229,242,224,0.2),#e5f2e0_82%)]" />
        </div>

        <div className="relative z-10 mx-auto max-w-4xl text-center">
          <Image
            src="/liuyao-logo.png"
            alt={`${siteConfig.appName} - ${siteConfig.productName} App 图标`}
            width={104}
            height={104}
            className="mx-auto mb-8 rounded-[26px] border-2 border-[#7b4e2d] shadow-[0_8px_0_rgba(123,78,45,0.18)]"
            priority
          />
          <h1 className="mx-auto max-w-3xl text-[#603718]">
            <span className="mb-4 block text-xs font-extrabold tracking-[0.32em] text-[#7b4e2d] sm:text-sm">
              {siteConfig.appName} · {siteConfig.productName}官网
            </span>
            <span className="block text-4xl font-extrabold leading-tight tracking-tight sm:text-6xl">
              一关一关闯
              <br />
              把六爻基础记熟
            </span>
          </h1>
          <p className="mx-auto mt-6 max-w-2xl text-sm leading-8 text-[#51443c] sm:text-base">
            「{siteConfig.appName}」（{siteConfig.productName}）把五行、天干地支到起卦装盘、断卦的基础，排成一张三阶段的关卡地图。
            先看图，再做题，铜钱和连胜陪你每天记一点。学习记录只留在你的手机里。
          </p>
          <DownloadButtons
            appStoreUrl={siteConfig.appStoreUrl}
            apkDownloadUrl={siteConfig.apkDownloadUrl}
          />
        </div>
      </section>

      <section
        aria-label="十二地支生肖插画"
        className="relative -mt-20 overflow-hidden border-y border-[#7b4e2d]/20 bg-[#fdf9ee] py-3 sm:py-4"
      >
        <div className="zodiac-marquee-mask mx-auto flex max-w-[1600px] flex-col gap-1.5 sm:gap-2">
          {[
            { id: "top", items: zodiacRowTop, trackClass: "zodiac-track-left" },
            { id: "bottom", items: zodiacRowBottom, trackClass: "zodiac-track-right" },
          ].map((row) => (
            <div key={row.id} className="overflow-hidden pb-1.5 last:pb-1">
              <div className={`flex w-max ${row.trackClass}`}>
                {[0, 1].map((copy) => (
                  <div
                    key={copy}
                    aria-hidden={copy === 1}
                    className="flex shrink-0 gap-3 pr-3 sm:gap-3.5 sm:pr-3.5"
                  >
                    {row.items.map((item, idx) => (
                      <div
                        key={`${row.id}-${copy}-${idx}-${item.branch}`}
                        className="group/card relative h-32 w-32 shrink-0 overflow-hidden rounded-2xl border-2 border-[#7b4e2d]/85 bg-[#fffdf7] shadow-[0_5px_0_rgba(123,78,45,0.14)] sm:h-40 sm:w-40"
                      >
                        <Image
                          src={item.src}
                          alt={copy === 0 && idx < 6 ? `${item.branch}${item.animal}（${item.element}）` : ""}
                          fill
                          sizes="(min-width: 640px) 160px, 128px"
                          className="object-cover transition-transform duration-300 ease-out group-hover/card:scale-105"
                        />
                        <span className="pointer-events-none absolute bottom-2 left-2 rounded-full bg-[#1c1c15]/70 px-2 py-0.5 text-[11px] font-bold text-[#fffdf7] opacity-0 backdrop-blur-sm transition-opacity duration-200 group-hover/card:opacity-100">
                          {item.branch}{item.animal} · {item.element}
                        </span>
                      </div>
                    ))}
                  </div>
                ))}
              </div>
            </div>
          ))}
        </div>
      </section>

      <section
        id="map"
        className="bg-paper-dots relative overflow-hidden border-b border-[#7b4e2d]/15 px-5 py-24 sm:px-8"
      >
        <div className="relative mx-auto grid max-w-6xl items-center gap-12 lg:grid-cols-[0.95fr_1.05fr]">
          <LiveDemoPhone />
          <div>
            <p className="text-xs font-extrabold uppercase tracking-[0.42em] text-[#7b4e2d]">
              Interactive Demo · Lesson Map
            </p>
            <h2 className="mt-5 max-w-xl text-3xl font-extrabold leading-tight text-[#603718] sm:text-5xl">
              打开就是关卡地图
            </h2>
            <p className="mt-5 max-w-2xl text-sm leading-8 text-[#51443c] sm:text-base">
              不用再在几个页签之间找。地图就是首页，Coinny 站在你当前这一关旁边——你可以直接在左边的手机框里上下滑动、点「开始」试做一课地支题，体验连击和铜钱结算。顶部细状态栏放着连胜、铜钱、到期复习和「我的」，滑远了也能一键回到当前课程。
            </p>
            <div className="mt-6 flex flex-wrap items-center gap-4">
              <Link
                href="/chapter-map"
                className="rounded-full border-2 border-[#7b4e2d] bg-[#fffdf7] px-5 py-2 text-xs font-extrabold text-[#603718] shadow-[0_3px_0_#7b4e2d] transition hover:translate-y-0.5 hover:shadow-[0_1.5px_0_#7b4e2d]"
              >
                全屏打开试玩 ↗
              </Link>
              <span className="text-xs font-bold text-[#7a5a47]">
                支持键盘 1-4 选项与回车提交
              </span>
            </div>
            <div className="mt-10 grid gap-4 sm:grid-cols-3">
              {notes.map((note) => (
                <article key={note.title} className="biscuit rounded-2xl p-4">
                  <h3 className="text-xl font-extrabold text-[#603718]">{note.title}</h3>
                  <p className="mt-2 text-xs leading-6 text-[#7a5a47]">{note.body}</p>
                </article>
              ))}
            </div>
          </div>
        </div>
      </section>

      <section
        id="charts"
        className="relative border-b border-[#7b4e2d]/15 bg-[#fdf9ee] px-5 py-24 sm:px-8"
      >
        <div className="mx-auto max-w-6xl">
          <div className="mx-auto max-w-3xl text-center">
            <p className="text-xs font-extrabold uppercase tracking-[0.42em] text-[#7b4e2d]">
              Charts
            </p>
            <h2 className="mt-5 text-3xl font-extrabold text-[#603718] sm:text-5xl">
              对照表换成了一张张图
            </h2>
            <p className="mx-auto mt-5 max-w-2xl text-sm leading-8 text-[#51443c] sm:text-base">
              相生沿外圈转一圈，相克连成五角星；天干地支的阴阳、方位、月份和时段都画在盘上。
              课前先看一眼图，做题时随时能翻出来对照。
            </p>
          </div>
          <div className="mx-auto mt-12 grid max-w-3xl gap-6 sm:grid-cols-2">
            <figure className="biscuit overflow-hidden rounded-3xl">
              <WuXingDiagram relation="sheng" />
              <figcaption className="border-t-2 border-[#7b4e2d] py-3 text-center text-sm font-extrabold text-[#603718]">
                五行相生
              </figcaption>
            </figure>
            <figure className="biscuit overflow-hidden rounded-3xl">
              <WuXingDiagram relation="ke" />
              <figcaption className="border-t-2 border-[#7b4e2d] py-3 text-center text-sm font-extrabold text-[#603718]">
                五行相克
              </figcaption>
            </figure>
          </div>
          <div className="mx-auto mt-10 flex max-w-3xl flex-wrap justify-center gap-2">
            {charts.map((chart) => (
              <span
                key={chart}
                className="rounded-full border-2 border-[#7b4e2d] bg-[#fffdf7] px-4 py-1.5 text-xs font-extrabold text-[#603718] shadow-[0_3px_0_#7b4e2d]"
              >
                {chart}
              </span>
            ))}
          </div>
        </div>
      </section>

      <section id="features" className="relative mx-auto max-w-6xl px-5 py-24 sm:px-8 sm:py-32">
        <div className="space-y-24">
          {highlights.map((item, index) => (
            <article
              key={item.title}
              className={`grid items-center gap-10 md:grid-cols-2 ${index % 2 === 1 ? "md:[&>*:first-child]:order-2" : ""
                }`}
            >
              <div>{item.phone}</div>
              <div className="mx-auto max-w-md text-center md:text-left">
                <p className="mb-4 text-xs font-extrabold uppercase tracking-[0.32em] text-[#7b4e2d]">
                  0{index + 1}
                </p>
                <h2 className="text-3xl font-extrabold text-[#603718] sm:text-5xl">{item.title}</h2>
                <p className="mt-5 text-sm leading-8 text-[#51443c] sm:text-base">{item.body}</p>
              </div>
            </article>
          ))}
        </div>
      </section>

      <section
        id="modules"
        className="relative border-y border-[#7b4e2d]/15 bg-[#fdf9ee] px-5 py-28 sm:px-8"
      >
        <div className="mx-auto max-w-4xl text-center">
          <p className="text-xs font-extrabold uppercase tracking-[0.42em] text-[#7b4e2d]">
            Three Stages
          </p>
          <h2 className="mt-5 text-3xl font-extrabold text-[#603718] sm:text-5xl">
            记的是对应关系，不是玄学结论
          </h2>
          <p className="mx-auto mt-5 max-w-2xl text-sm leading-8 text-[#51443c]">
            从五行生克一路走到判断旺相，按三个阶段往下闯。这是记忆工具，不替你起卦，也不替你做判断。
          </p>
          <div className="mt-12 grid gap-4 text-left md:grid-cols-3">
            {stages.map((stage, index) => (
              <article key={stage.title} className={`rounded-3xl border-2 p-5 shadow-[0_5px_0_rgba(0,0,0,0.12)] ${stage.tone}`}>
                <div className={`mb-4 h-1.5 w-10 rounded-full ${stage.bar}`} />
                <p className="text-[11px] font-extrabold tracking-[0.2em] opacity-70">阶段 {index + 1}</p>
                <h3 className="mt-1 text-xl font-extrabold">{stage.title}</h3>
                <ul className="mt-4 flex flex-wrap gap-1.5">
                  {stage.chapters.map((chapter) => (
                    <li key={chapter} className="rounded-full bg-white/70 px-2.5 py-1 text-xs font-bold">
                      {chapter}
                    </li>
                  ))}
                </ul>
              </article>
            ))}
          </div>
        </div>
      </section>

      <section
        id="contact"
        className="relative mx-auto flex min-h-[560px] max-w-5xl flex-col items-center justify-center px-5 py-24 text-center sm:px-8"
      >
        <div className="biscuit flex items-center gap-3 rounded-2xl px-4 py-3">
          <Image src="/liuyao-logo.png" alt="" width={36} height={36} className="rounded-lg" />
          <span className="text-lg font-extrabold tracking-[0.18em] text-[#603718]">{siteConfig.appName}</span>
        </div>
        <h2 className="mt-12 text-3xl font-extrabold text-[#603718] sm:text-5xl">
          把基础对应关系留在手头
        </h2>
        <p className="mx-auto mt-5 max-w-xl text-sm leading-8 text-[#51443c]">
          {siteConfig.appName}（{siteConfig.productName}）官方网站：{siteConfig.siteHost}。反馈、备案和合作请发邮件。
        </p>
        <a
          href={`mailto:${siteConfig.contactEmail}`}
          className="tactile-btn mt-9 rounded-full px-8 py-3 text-sm font-extrabold"
        >
          {siteConfig.contactEmail}
        </a>
      </section>

      <footer className="border-t border-[#7b4e2d]/20 bg-[#fdf9ee] px-5 py-10 text-center text-xs leading-7 text-[#7a5a47] sm:px-8">
        <div className="mx-auto flex max-w-5xl flex-wrap items-center justify-center gap-x-6 gap-y-2">
          <Link href="/user-agreement" className="font-bold hover:text-[#603718]">
            用户协议
          </Link>
          <Link href="/privacy-policy" className="font-bold hover:text-[#603718]">
            隐私政策
          </Link>
          <span>版权所有者：{siteConfig.ownerName}</span>
          <a href="https://beian.miit.gov.cn/" target="_blank" rel="noopener noreferrer">网站备案信息：{siteConfig.icpRecordNumber}</a>
        </div>
        <p className="mt-4">
          Copyright © {new Date().getFullYear()} {siteConfig.ownerName}. All Rights Reserved.
        </p>
      </footer>
    </main>
  );
}

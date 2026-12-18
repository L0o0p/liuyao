import Image from "next/image";

function PhoneFrame({
  label,
  children,
}: {
  label: string;
  children: React.ReactNode;
}) {
  return (
    <figure className="mx-auto w-full max-w-[300px]">
      <div className="rounded-[36px] border-[7px] border-[#5c381e] bg-[#fdf9ee] p-2 shadow-[0_24px_50px_rgba(92,56,30,0.16)]">
        <div className="bg-paper-dots overflow-hidden rounded-[26px]">
          <div className="flex justify-center pt-2">
            <div className="h-1.5 w-16 rounded-full bg-[#7b4e2d]/25" />
          </div>
          <div className="px-3 pb-3 pt-3">{children}</div>
        </div>
      </div>
      <figcaption className="mt-3 text-center text-[11px] font-semibold tracking-[0.18em] text-[#7a5a47]">
        {label} · 界面示意
      </figcaption>
    </figure>
  );
}

function CoinIcon({ size = 14 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" aria-hidden className="shrink-0">
      <circle cx="12" cy="12" r="10.5" fill="#f5c24a" stroke="#b9851a" strokeWidth="2" />
      <rect x="8.5" y="8.5" width="7" height="7" rx="1" fill="#fff6d8" stroke="#b9851a" strokeWidth="1.6" />
    </svg>
  );
}

function FlameIcon({ size = 14 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" aria-hidden className="shrink-0">
      <path
        d="M12 2c1 3.5 5 5.5 5 10.5A5 5 0 0 1 7 12.5c0-2 1-3.5 2-4.5.2 1.6 1 2.6 2 3 0-3 0-6 1-9Z"
        fill="#ff9a3c"
        stroke="#c2581b"
        strokeWidth="1.6"
        strokeLinejoin="round"
      />
    </svg>
  );
}

/** 地图顶部那条细状态条：左边连胜，右边铜钱、到期复习和「我的」。 */
function StatusBar() {
  return (
    <div className="flex items-center justify-between text-[11px] font-extrabold text-[#603718]">
      <span className="flex items-center gap-1">
        <FlameIcon /> 12 天
      </span>
      <div className="flex items-center gap-2">
        <span className="flex items-center gap-1">
          <CoinIcon /> 260
        </span>
        <span className="rounded-full border border-[#b9851a] bg-[#fff1cf] px-2 py-0.5 text-[10px] text-[#3d2a00]">
          温故 8
        </span>
        <span className="flex h-5 w-5 items-center justify-center rounded-full border border-[#7b4e2d] bg-[#fffdf7] text-[9px]">
          我
        </span>
      </div>
    </div>
  );
}

type NodeState = "done" | "current" | "locked";

const mapNodes: { state: NodeState; offset: string; label: string }[] = [
  { state: "done", offset: "translate-x-0", label: "✓" },
  { state: "done", offset: "translate-x-8", label: "✓" },
  { state: "current", offset: "translate-x-12", label: "★" },
  { state: "locked", offset: "translate-x-6", label: "" },
  { state: "locked", offset: "-translate-x-2", label: "" },
];

export function MapPhone() {
  return (
    <PhoneFrame label="关卡地图">
      <StatusBar />
      <div className="mt-3 flex items-center justify-between rounded-2xl border-2 border-[#5c9632] bg-[#8cd04f] px-3 py-2 text-[#1e3510] shadow-[0_4px_0_#5c9632]">
        <div>
          <p className="text-[9px] font-bold opacity-80">符号基础 · 第 3 单元</p>
          <p className="text-sm font-extrabold">地支</p>
        </div>
        <span className="border-l-2 border-[#1e3510]/30 pl-2 text-[10px] font-bold">手册</span>
      </div>
      <div className="relative mt-4 flex h-[250px] flex-col items-center gap-3">
        {mapNodes.map((node, index) => (
          <div key={index} className={`relative ${node.offset}`}>
            {node.state === "current" && (
              <span className="absolute -top-6 left-1/2 -translate-x-1/2 whitespace-nowrap rounded-lg border-2 border-[#5c9632] bg-white px-2 py-0.5 text-[10px] font-extrabold text-[#1e3510]">
                开始
              </span>
            )}
            <div
              className={`flex h-10 w-11 items-center justify-center rounded-full border-2 text-sm font-extrabold ${
                node.state === "done"
                  ? "border-[#5c9632] bg-[#8cd04f] text-[#1e3510] shadow-[0_4px_0_#5c9632]"
                  : node.state === "current"
                    ? "border-white bg-[#8cd04f] text-[#1e3510] shadow-[0_5px_0_#5c9632] ring-4 ring-[#8cd04f]/35"
                    : "border-[#d6c3b8] bg-[#efe8da] text-[#b4a294] shadow-[0_4px_0_#d6c3b8]"
              }`}
            >
              {node.label}
            </div>
          </div>
        ))}
        <Image
          src="/coinny-idle-poster.png"
          alt="Coinny"
          width={72}
          height={72}
          className="absolute left-0 top-[72px]"
        />
      </div>
    </PhoneFrame>
  );
}

export function QuizPhone() {
  const options = ["木", "火", "土", "金"] as const;

  return (
    <PhoneFrame label="做题">
      <div className="flex items-center gap-2">
        <div className="h-2.5 flex-1 overflow-hidden rounded-full bg-[#e6e2d8]">
          <div className="h-full w-3/5 rounded-full bg-[#8cd04f]" />
        </div>
        <span className="rounded-full border border-[#c2581b] bg-[#ffe6cf] px-2 py-0.5 text-[10px] font-extrabold text-[#7a2e05]">
          连对 ×5
        </span>
      </div>
      <div className="biscuit mt-3 rounded-2xl px-3 py-4">
        <div className="flex items-center justify-between">
          <p className="text-[10px] font-bold tracking-[0.2em] text-[#b87c14]">答题</p>
          <span className="rounded-full border border-[#7b4e2d]/30 bg-[#fffdf7] px-2 py-0.5 text-[10px] font-bold text-[#603718]">
            查图
          </span>
        </div>
        <p className="mt-2 text-xl font-extrabold text-[#603718]">寅的五行是？</p>
      </div>
      <div className="mt-3 grid grid-cols-2 gap-2">
        {options.map((option) => (
          <div
            key={option}
            className={`rounded-2xl border-2 py-3 text-center text-base font-extrabold shadow-[0_3px_0_#5c381e] ${
              option === "木"
                ? "border-[#5c9632] bg-[#e7f6dc] text-[#1e3510]"
                : "border-[#7b4e2d] bg-[#fffdf7] text-[#603718]"
            }`}
          >
            {option}
          </div>
        ))}
      </div>
      <div className="mt-3 rounded-2xl border-2 border-[#5c9632] bg-[#e7f6dc] px-3 py-2 text-[11px] font-extrabold text-[#1e3510]">
        答对了！寅卯属木，在东方。
      </div>
    </PhoneFrame>
  );
}

export function ResultPhone() {
  return (
    <PhoneFrame label="本课完成">
      <div className="flex flex-col items-center pt-2">
        <div className="relative">
          <span className="absolute -left-6 top-2 h-2 w-2 rotate-12 rounded-sm bg-[#f5c24a]" />
          <span className="absolute -right-5 top-0 h-2 w-1.5 -rotate-12 rounded-sm bg-[#e39a6b]" />
          <span className="absolute -right-8 top-10 h-1.5 w-1.5 rounded-full bg-[#8cd04f]" />
          <Image src="/coinny-poster.png" alt="Coinny 庆祝" width={96} height={96} />
        </div>
        <p className="mt-2 text-lg font-extrabold text-[#603718]">本课完成！</p>
      </div>
      <div className="mt-3 grid grid-cols-3 gap-1.5">
        <Stat label="铜钱" value="+15" className="border-[#b9851a] bg-[#fff1cf] text-[#3d2a00]" />
        <Stat label="正确率" value="100%" className="border-[#5c9632] bg-[#e7f6dc] text-[#1e3510]" />
        <Stat label="用时" value="2:41" className="border-[#7b4e2d] bg-[#fffdf7] text-[#603718]" />
      </div>
      <p className="mt-3 text-center text-[10px] font-semibold text-[#7a5a47]">
        首次完成 +10，全对再 +5
      </p>
      <div className="tactile-btn mt-3 rounded-full py-2.5 text-center text-sm font-extrabold">继续</div>
    </PhoneFrame>
  );
}

const weekDays = ["一", "二", "三", "四", "五", "六", "日"] as const;

export function StreakPhone() {
  return (
    <PhoneFrame label="连胜">
      <div className="flex flex-col items-center pt-1">
        <FlameIcon size={44} />
        <p className="mt-1 text-3xl font-extrabold leading-none text-[#c2581b]">12</p>
        <p className="mt-1 text-[11px] font-bold text-[#7a5a47]">天连胜</p>
      </div>
      <div className="biscuit mt-3 grid grid-cols-7 gap-1 rounded-2xl p-2">
        {weekDays.map((day, index) => (
          <div key={day} className="flex flex-col items-center gap-1">
            <span className="text-[9px] font-bold text-[#83746b]">{day}</span>
            <span
              className={`flex h-5 w-5 items-center justify-center rounded-full text-[9px] font-extrabold ${
                index === 3
                  ? "border border-[#5b8fc7] bg-[#dcecff] text-[#1e3a8a]"
                  : index < 6
                    ? "bg-[#ff9a3c] text-white"
                    : "border border-dashed border-[#d6c3b8] text-[#b4a294]"
              }`}
            >
              {index === 3 ? "护" : index < 6 ? "✓" : ""}
            </span>
          </div>
        ))}
      </div>
      <div className="mt-3 space-y-2 text-[10px] leading-5 text-[#51443c]">
        <div className="flex items-center justify-between rounded-xl border-2 border-[#7b4e2d]/40 bg-[#fffdf7] px-2 py-1.5">
          <span className="font-extrabold text-[#603718]">连胜护身符</span>
          <span className="flex items-center gap-1 font-bold">
            <CoinIcon size={12} /> 50
          </span>
        </div>
        <p>漏学一天自动抵掉一次，最多带两个。</p>
      </div>
    </PhoneFrame>
  );
}

export function MinePhone() {
  return (
    <PhoneFrame label="我的">
      <p className="text-lg font-extrabold text-[#603718]">我的</p>
      <div className="biscuit mt-3 rounded-2xl p-3">
        <p className="text-[11px] font-bold text-[#7b4e2d]">里程碑</p>
        <div className="mt-2 flex gap-1.5">
          {["五行生克", "天干", "地支"].map((unit) => (
            <span
              key={unit}
              className="rounded-full border border-[#5c9632] bg-[#e7f6dc] px-2 py-0.5 text-[10px] font-bold text-[#1e3510]"
            >
              ✓ {unit}
            </span>
          ))}
        </div>
      </div>
      <div className="biscuit mt-2 rounded-2xl p-3">
        <p className="text-[11px] font-bold text-[#7b4e2d]">薄弱点</p>
        <ul className="mt-1.5 space-y-1 text-[11px] font-semibold text-[#51443c]">
          <li className="flex justify-between">
            <span>巳的方位</span>
            <span className="text-[#a8582f]">错 4 次</span>
          </li>
          <li className="flex justify-between">
            <span>辛的阴阳</span>
            <span className="text-[#a8582f]">错 3 次</span>
          </li>
        </ul>
        <div className="mt-2 rounded-full border-2 border-[#a8582f] bg-[#fbe6d8] py-1 text-center text-[10px] font-extrabold text-[#3b1a06]">
          去练这些
        </div>
      </div>
      <div className="mt-2 grid grid-cols-2 gap-1.5">
        <div className="rounded-full border-2 border-[#7b4e2d] bg-[#fffdf7] py-1.5 text-center text-[10px] font-extrabold text-[#603718] shadow-[0_3px_0_#7b4e2d]">
          导出数据
        </div>
        <div className="rounded-full border-2 border-[#7b4e2d] bg-[#fdf9ee] py-1.5 text-center text-[10px] font-extrabold text-[#603718] shadow-[0_3px_0_#7b4e2d]">
          导入数据
        </div>
      </div>
    </PhoneFrame>
  );
}

function Stat({
  label,
  value,
  className,
}: {
  label: string;
  value: string;
  className: string;
}) {
  return (
    <div className={`rounded-xl border-2 px-1 py-2 text-center ${className}`}>
      <p className="text-[9px] font-bold">{label}</p>
      <p className="text-lg font-extrabold leading-none">{value}</p>
    </div>
  );
}

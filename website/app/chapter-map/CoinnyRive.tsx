"use client";

import { createContext, useContext, useEffect, useState, type ReactNode } from "react";
import { preload } from "react-dom";
import {
  EventType,
  RuntimeLoader,
  useRive,
  useRiveFile,
  type Event as RiveEvent,
  type Rive,
  type RiveFile,
} from "@rive-app/react-canvas";

const WASM_URL = "/rive/rive.wasm";
const RIV_URL = "/coinny.riv";

// WASM 放在 public/rive/ 自己托管，不走 unpkg（国内访问慢且不稳）。
// 升级 @rive-app/react-canvas 后要重新拷一份 node_modules/@rive-app/canvas/rive.wasm。
RuntimeLoader.setWasmUrl(WASM_URL);

const ARTBOARD = "iPhone 16 Pro - 1";

/**
 * coinny.riv 里有三条时间轴：
 * - idle：约 2 秒一轮的待机，循环播放。
 * - wave：约 1.5 秒的挥手，播一次。第一帧和 idle 一样（举着一只手），接在 idle 前后看不出跳动。
 * - celebrate：约 1.35 秒的蹲—跳—落地，播一次，停在双手放下的站姿。
 */
export type CoinnyMood = "greet" | "celebrate";

const moods = {
  /** 关卡地图：一直 idle，打开时挥一次手，之后隔一会儿再挥，点一下也挥。 */
  greet: { base: "idle", accent: "wave", every: 8000, poster: "/coinny-idle-poster.png" },
  /** 完成页：反复跳起来庆祝。 */
  celebrate: { base: null, accent: "celebrate", every: 4000, poster: "/coinny-poster.png" },
} as const;

/**
 * riveFile 走 context 而不是 props：React 开发模式会把变化的 props 深拷进性能面板，
 * RiveFile 的对象图很大，13 个 Coinny 一起传会把主线程卡十几秒。
 */
const CoinnyFileContext = createContext<{ file: RiveFile | null; failed: boolean }>({
  file: null,
  failed: false,
});

/** 整页只取一次 .riv，每个 Coinny 共用。 */
export function CoinnyFileProvider({ children }: { children: ReactNode }) {
  // 在 HTML 里加 <link rel="preload">，和页面 JS 并行下载，不用等水合后再请求。
  preload(WASM_URL, { as: "fetch", crossOrigin: "anonymous" });
  preload(RIV_URL, { as: "fetch", crossOrigin: "anonymous" });

  const { riveFile, status } = useRiveFile({ src: RIV_URL });
  // useRiveFile 在加载完成前就会返回对象，要等 success 才能交给 useRive。
  const value = { file: status === "success" ? riveFile : null, failed: status === "failed" };
  return <CoinnyFileContext.Provider value={value}>{children}</CoinnyFileContext.Provider>;
}

export function CoinnyRive({
  size,
  mood,
  autoReplay = true,
}: {
  size: number;
  mood: CoinnyMood;
  /** 是否隔一会儿自动再挥手 / 再跳。关掉后只在打开时和点击时播。 */
  autoReplay?: boolean;
}) {
  const { file, failed } = useContext(CoinnyFileContext);
  const [drawn, setDrawn] = useState(false);
  const plan = moods[mood];
  const { rive, RiveComponent } = useRive(
    file ? { riveFile: file, artboard: ARTBOARD, animations: plan.base ?? plan.accent, autoplay: false } : null,
  );

  useEffect(() => {
    if (!rive) return;
    const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    // 等 Rive 真正画出一帧再撤掉占位图，避免中间空一下。
    const frame = requestAnimationFrame(() => requestAnimationFrame(() => setDrawn(true)));

    // 减少动态效果时只画第一帧，点击仍然可以播。
    if (reducedMotion) {
      rive.drawFrame();
      return () => cancelAnimationFrame(frame);
    }

    // 挥手播完后回到 idle。stop 事件带着被停掉的动画名，只认 accent 自然播完的那次。
    const onStop = (event: RiveEvent) => {
      const names = Array.isArray(event.data) ? (event.data as string[]) : [];
      if (plan.base && names.includes(plan.accent)) rive.play(plan.base);
    };
    rive.on(EventType.Stop, onStop);

    playAccent(rive, mood);
    const timer = autoReplay ? window.setInterval(() => playAccent(rive, mood), plan.every) : 0;
    return () => {
      cancelAnimationFrame(frame);
      window.clearInterval(timer);
      rive.off(EventType.Stop, onStop);
    };
  }, [rive, mood, plan, autoReplay]);

  return (
    <div className="relative" style={{ width: size, height: size }} onClick={() => rive && playAccent(rive, mood)}>
      {/* 占位图是对应动画第一帧的导出，构图和画布完全一致，切换时看不出跳动。 */}
      {(!drawn || failed) && (
        // eslint-disable-next-line @next/next/no-img-element -- 小图直出，不需要 next/image 的懒加载和改尺寸
        <img
          src={plan.poster}
          alt=""
          width={size}
          height={size}
          fetchPriority="high"
          className="absolute inset-0"
        />
      )}
      {!failed && <RiveComponent aria-hidden="true" />}
    </div>
  );
}

/**
 * 播一次挥手或庆祝。one-shot 动画播完后再调 play 不会重头开始，要先 stop；
 * greet 时同时停掉 idle，两条时间轴叠在一起会互相拉扯。
 */
function playAccent(rive: Rive, mood: CoinnyMood) {
  const { base, accent } = moods[mood];
  if (base) rive.stop(base);
  rive.stop(accent);
  rive.play(accent);
}

"use client";

import { createContext, useContext, useEffect, useState, type ReactNode } from "react";
import { preload } from "react-dom";
import { RuntimeLoader, useRive, useRiveFile, type Rive, type RiveFile } from "@rive-app/react-canvas";

const WASM_URL = "/rive/rive.wasm";
const RIV_URL = "/coinny.riv";

// WASM 放在 public/rive/ 自己托管，不走 unpkg（国内访问慢且不稳）。
// 升级 @rive-app/react-canvas 后要重新拷一份 node_modules/@rive-app/canvas/rive.wasm。
RuntimeLoader.setWasmUrl(WASM_URL);

const ARTBOARD = "iPhone 16 Pro - 1";
const ANIMATION = "celebrate";
/** celebrate 本身约 1.35 秒，播完停在站立姿势；隔一会儿再跳一次。 */
const REPLAY_EVERY_MS = 4000;

/**
 * riveFile 走 context 而不是 props：React 开发模式会把变化的 props 深拷进性能面板，
 * RiveFile 的对象图很大，13 个 Coinny 一起传会把主线程卡十几秒。
 */
const CoinnyFileContext = createContext<{ file: RiveFile | null; failed: boolean }>({
  file: null,
  failed: false,
});

/** 整页只取一次 .riv，每章的 Coinny 共用。 */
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
  autoReplay,
}: {
  size: number;
  /** 只让当前章节的 Coinny 反复庆祝，其他章节播一次就停。 */
  autoReplay: boolean;
}) {
  const { file, failed } = useContext(CoinnyFileContext);
  const [drawn, setDrawn] = useState(false);
  const { rive, RiveComponent } = useRive(
    file ? { riveFile: file, artboard: ARTBOARD, animations: ANIMATION, autoplay: false } : null,
  );

  useEffect(() => {
    if (!rive) return;
    const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    // 减少动态效果时只画第一帧，点击仍然可以播。
    if (reducedMotion) rive.drawFrame();
    else rive.play(ANIMATION);
    // 等 Rive 真正画出一帧再撤掉占位图，避免中间空一下。
    const frame = requestAnimationFrame(() => requestAnimationFrame(() => setDrawn(true)));
    if (reducedMotion || !autoReplay) return () => cancelAnimationFrame(frame);
    const timer = window.setInterval(() => replay(rive), REPLAY_EVERY_MS);
    return () => {
      cancelAnimationFrame(frame);
      window.clearInterval(timer);
    };
  }, [rive, autoReplay]);

  return (
    <div className="relative" style={{ width: size, height: size }} onClick={() => rive && replay(rive)}>
      {/* 占位图是 celebrate 第一帧的导出，构图和画布完全一致，切换时看不出跳动。 */}
      {(!drawn || failed) && (
        // eslint-disable-next-line @next/next/no-img-element -- 小图直出，不需要 next/image 的懒加载和改尺寸
        <img
          src="/coinny-poster.png"
          alt=""
          width={size}
          height={size}
          fetchPriority={autoReplay ? "high" : "auto"}
          className="absolute inset-0"
        />
      )}
      {!failed && <RiveComponent aria-hidden="true" />}
    </div>
  );
}

/** one-shot 动画播完后再调 play 不会重头开始，要先 stop。 */
function replay(rive: Rive) {
  rive.stop(ANIMATION);
  rive.play(ANIMATION);
}

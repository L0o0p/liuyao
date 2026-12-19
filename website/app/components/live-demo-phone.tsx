"use client";

import { useState } from "react";

export function LiveDemoPhone() {
  const [reloadKey, setReloadKey] = useState(0);
  const [mobileActive, setMobileActive] = useState(false);

  return (
    <figure className="mx-auto w-full max-w-[366px]">
      <div className="rounded-[42px] border-[7px] border-[#5c381e] bg-[#fdf9ee] p-2 shadow-[0_24px_50px_rgba(92,56,30,0.18)]">
        <div className="relative overflow-hidden rounded-[32px] bg-[#fdf9ee]">
          <div className="flex items-center justify-between border-b border-[#7b4e2d]/12 bg-[#fdf9ee] px-4 py-2">
            <span className="flex items-center gap-1.5 text-[10px] font-extrabold tracking-[0.14em] text-[#7a5a47]">
              <span className="inline-block h-2 w-2 rounded-full bg-[#8cd04f]" />
              在线试玩
            </span>
            <div className="h-1.5 w-14 rounded-full bg-[#7b4e2d]/25" />
            <button
              type="button"
              onClick={() => {
                setReloadKey((n) => n + 1);
                setMobileActive(false);
              }}
              className="text-[10px] font-extrabold text-[#603718] underline-offset-2 hover:underline"
            >
              重置
            </button>
          </div>

          <div className="relative h-[640px] w-full">
            <iframe
              key={reloadKey}
              src="/chapter-map"
              title="六爻入门速记关卡地图在线试玩"
              loading="lazy"
              className="h-full w-full border-0 bg-[#fdf9ee]"
            />

            {!mobileActive && (
              <div className="absolute inset-0 flex flex-col items-center justify-end bg-gradient-to-t from-[#fdf9ee] via-[#fdf9ee]/65 to-transparent p-5 text-center md:hidden">
                <button
                  type="button"
                  onClick={() => setMobileActive(true)}
                  className="rounded-full border-2 border-[#7b4e2d] bg-[#fffdf7] px-5 py-2 text-xs font-extrabold text-[#603718] shadow-[0_3px_0_#7b4e2d]"
                >
                  点此在框内试玩
                </button>
              </div>
            )}
          </div>
        </div>
      </div>

      <figcaption className="mt-3 text-center text-[11px] font-semibold tracking-[0.14em] text-[#7a5a47]">
        上下滑动地图 · 点「开始」可试做一课
      </figcaption>
    </figure>
  );
}

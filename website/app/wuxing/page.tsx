import type { Metadata } from "next";
import { WuXingBadge, WuXingDiagram, WuXingGlyph, wuXingInfo, wuXingOrder } from "../components/wuxing";

export const metadata: Metadata = {
  title: "五行相生（演示）",
  robots: { index: false, follow: false },
};

export default function WuXingPage() {
  return (
    <main className="mx-auto flex min-h-screen max-w-2xl flex-col items-center gap-8 bg-wuxing-paper p-6">
      <div className="grid w-full gap-4 sm:grid-cols-2">
        <WuXingDiagram relation="sheng" />
        <WuXingDiagram relation="ke" />
      </div>
      <div className="flex flex-wrap justify-center gap-4">
        {wuXingOrder.map((e) => (
          <WuXingBadge key={e} element={e} size={96} />
        ))}
      </div>
      <div className="flex flex-wrap justify-center gap-4">
        {wuXingOrder.map((e) => (
          <svg key={e} width={64} height={64} viewBox="0 0 64 64" aria-hidden>
            <rect width="64" height="64" rx="16" className={wuXingInfo[e].face} />
            <WuXingGlyph element={e} x={8} y={8} width={48} height={48} />
          </svg>
        ))}
      </div>
    </main>
  );
}

import type { Metadata } from "next";
import LessonComplete from "./LessonComplete";

export const metadata: Metadata = {
  title: "课程完成（演示）",
  robots: { index: false, follow: false },
};

type Search = Record<string, string | string[] | undefined>;

/** 结果是从地址栏带过来的，可能被手改，统一转成范围内的整数。 */
function readInt(search: Search, key: string, min: number, max: number, fallback: number) {
  const raw = search[key];
  const n = Number.parseInt(Array.isArray(raw) ? raw[0] : (raw ?? ""), 10);
  return Number.isFinite(n) ? Math.min(max, Math.max(min, n)) : fallback;
}

export default async function LessonCompletePage({ searchParams }: { searchParams: Promise<Search> }) {
  const search = await searchParams;
  // 直接打开这个地址时给一组示例数据，方便单独看效果。
  const result = {
    xp: readInt(search, "xp", 0, 999, 15),
    accuracy: readInt(search, "acc", 0, 100, 100),
    seconds: readInt(search, "sec", 1, 99 * 60, 42),
    fixed: readInt(search, "fixed", 0, 99, 0),
    total: readInt(search, "total", 1, 99, 3),
  };
  return <LessonComplete {...result} />;
}

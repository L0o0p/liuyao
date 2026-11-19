import type { Metadata } from "next";
import ChapterMap from "./ChapterMap";

export const metadata: Metadata = {
  title: "章节地图（演示）",
  robots: { index: false, follow: false },
};

export default function ChapterMapPage() {
  return <ChapterMap />;
}

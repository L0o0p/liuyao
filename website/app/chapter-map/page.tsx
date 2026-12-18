import type { Metadata } from "next";
import ChapterMap from "./ChapterMap";

export const metadata: Metadata = {
  title: "关卡地图在线试玩",
  robots: { index: false, follow: false },
};

export default function ChapterMapPage() {
  return <ChapterMap />;
}

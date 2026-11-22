import type { Metadata } from "next";
import Lesson from "./Lesson";

export const metadata: Metadata = {
  title: "做题（演示）",
  robots: { index: false, follow: false },
};

export default function LessonPage() {
  return <Lesson />;
}

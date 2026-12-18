import type { Metadata } from "next";
import { Plus_Jakarta_Sans } from "next/font/google";
import "./globals.css";
import { siteConfig } from "./siteConfig";

const jakarta = Plus_Jakarta_Sans({
  variable: "--font-jakarta",
  subsets: ["latin"],
  weight: ["500", "600", "700", "800"],
});

const siteUrl = `https://${siteConfig.siteHost}`;
const defaultTitle = `${siteConfig.appName}官网 - ${siteConfig.productName} App | 闯关记熟天干地支与五行生克`;
const defaultDescription = `${siteConfig.appName}（${siteConfig.productName}）官方网站与 App 下载。把五行生克、天干地支、刑冲合害、十二长生和六十四卦排成三阶段关卡地图，先看图解再做题，配合铜钱与连胜激励，每天几分钟记熟六爻基础。支持 iOS 与 Android 下载。`;

const otherMeta: Record<string, string> = {
  "applicable-device": "pc,mobile",
};
if (siteConfig.baiduSiteVerification) {
  otherMeta["baidu-site-verification"] = siteConfig.baiduSiteVerification;
}

export const metadata: Metadata = {
  metadataBase: new URL(siteUrl),
  applicationName: siteConfig.appName,
  title: {
    default: defaultTitle,
    template: `%s | ${siteConfig.appName}（${siteConfig.productName}）`,
  },
  description: defaultDescription,
  keywords: [
    siteConfig.appName,
    `${siteConfig.appName}官网`,
    `${siteConfig.appName}App`,
    `${siteConfig.appName}下载`,
    siteConfig.productName,
    "六爻入门",
    "六爻基础",
    "天干地支速记",
    "五行生克图",
    "十二长生",
    "六十四卦速记",
  ],
  authors: [{ name: siteConfig.ownerName, url: siteUrl }],
  creator: siteConfig.ownerName,
  publisher: siteConfig.ownerName,
  alternates: {
    canonical: "/",
  },
  robots: {
    index: true,
    follow: true,
    googleBot: {
      index: true,
      follow: true,
      "max-image-preview": "large",
      "max-snippet": -1,
    },
  },
  openGraph: {
    type: "website",
    locale: "zh_CN",
    url: siteUrl,
    siteName: siteConfig.appName,
    title: `${siteConfig.appName}官网 - ${siteConfig.productName} App`,
    description: defaultDescription,
    images: [
      {
        url: "/liuyao-logo.png",
        width: 1024,
        height: 1024,
        alt: `${siteConfig.appName} - ${siteConfig.productName} App 图标`,
      },
    ],
  },
  twitter: {
    card: "summary",
    title: `${siteConfig.appName}官网 - ${siteConfig.productName} App`,
    description: defaultDescription,
    images: ["/liuyao-logo.png"],
  },
  verification: siteConfig.googleSiteVerification
    ? { google: siteConfig.googleSiteVerification }
    : undefined,
  other: otherMeta,
  icons: {
    icon: "/favicon.png",
    apple: "/apple-icon.png",
  },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="zh-CN">
      <body className={`${jakarta.variable} antialiased`}>{children}</body>
    </html>
  );
}

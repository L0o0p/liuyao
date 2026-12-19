import type { MetadataRoute } from "next";
import { siteConfig } from "./siteConfig";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: `${siteConfig.appName} - ${siteConfig.productName}`,
    short_name: siteConfig.appName,
    description: `${siteConfig.appName}（${siteConfig.productName}）官方网站与在线试玩`,
    start_url: "/",
    display: "standalone",
    background_color: "#fdf9ee",
    theme_color: "#fdf9ee",
    lang: "zh-CN",
    icons: [
      {
        src: "/favicon.png",
        sizes: "1024x1024",
        type: "image/png",
      },
      {
        src: "/apple-icon.png",
        sizes: "1024x1024",
        type: "image/png",
      },
    ],
  };
}


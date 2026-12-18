import type { MetadataRoute } from "next";
import { siteConfig } from "./siteConfig";

export default function sitemap(): MetadataRoute.Sitemap {
  const siteUrl = `https://${siteConfig.siteHost}`;
  const policyDate = new Date(siteConfig.policyUpdatedAt);

  return [
    {
      url: siteUrl,
      lastModified: new Date(),
      changeFrequency: "weekly",
      priority: 1,
    },
    {
      url: `${siteUrl}/privacy-policy`,
      lastModified: policyDate,
      changeFrequency: "yearly",
      priority: 0.3,
    },
    {
      url: `${siteUrl}/user-agreement`,
      lastModified: policyDate,
      changeFrequency: "yearly",
      priority: 0.3,
    },
  ];
}


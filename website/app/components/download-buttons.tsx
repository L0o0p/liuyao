"use client";

import { useState } from "react";

function AppleIcon() {
  return (
    <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor" aria-hidden className="-mt-0.5 shrink-0">
      <path d="M16.365 1.43c0 1.14-.493 2.27-1.177 3.08-.744.9-1.99 1.57-2.987 1.57-.18 0-.36-.02-.53-.06-.01-.18-.04-.56-.04-.95 0-1.15.572-2.27 1.206-2.98.804-.94 2.142-1.64 3.248-1.68.03.32.06.69.06 1.02Zm4.565 15.71c-.03.07-.463 1.58-1.518 3.12-.945 1.34-1.94 2.71-3.43 2.71-1.517 0-1.9-.88-3.63-.88-1.698 0-2.302.91-3.67.91-1.377 0-2.332-1.26-3.428-2.8-1.287-1.82-2.323-4.63-2.323-7.28 0-4.28 2.797-6.55 5.552-6.55 1.448 0 2.675.95 3.6.95.865 0 2.222-1.01 3.902-1.01.613 0 2.886.06 4.374 2.19-.13.09-2.383 1.37-2.383 4.19 0 3.26 2.854 4.42 2.955 4.45Z" />
    </svg>
  );
}

function AndroidApkIcon() {
  return (
    <svg
      width="18"
      height="18"
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="2.2"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden
      className="shrink-0"
    >
      <path d="M12 3v11" />
      <path d="m7 10 5 5 5-5" />
      <path d="M5 19h14" />
    </svg>
  );
}

export function DownloadButtons({
  appStoreUrl,
  apkDownloadUrl,
}: {
  appStoreUrl: string;
  apkDownloadUrl: string;
}) {
  const [pendingTip, setPendingTip] = useState<string | null>(null);

  const appStoreClass =
    "tactile-btn inline-flex items-center justify-center gap-2.5 rounded-full px-7 py-3.5 text-sm font-extrabold";
  const apkClass =
    "inline-flex items-center justify-center gap-2.5 rounded-full border-2 border-[#7b4e2d] bg-[#fffdf7]/90 px-7 py-3.5 text-sm font-extrabold text-[#603718] shadow-[0_4px_0_#7b4e2d] transition hover:translate-y-0.5 hover:shadow-[0_2px_0_#7b4e2d]";

  const isLocalApk = apkDownloadUrl.startsWith("/") && apkDownloadUrl.endsWith(".apk");

  return (
    <div className="mt-10 flex flex-col items-center">
      <div className="flex flex-wrap items-center justify-center gap-3.5">
        {appStoreUrl ? (
          <a href={appStoreUrl} target="_blank" rel="noopener noreferrer" className={appStoreClass}>
            <AppleIcon />
            App Store 下载
          </a>
        ) : (
          <button
            type="button"
            onClick={() => setPendingTip("iOS 版本即将上架 App Store，敬请期待")}
            className={appStoreClass}
          >
            <AppleIcon />
            App Store 下载
          </button>
        )}

        {apkDownloadUrl ? (
          <a
            href={apkDownloadUrl}
            download={isLocalApk ? "" : undefined}
            target={isLocalApk ? undefined : "_blank"}
            rel={isLocalApk ? undefined : "noopener noreferrer"}
            className={apkClass}
          >
            <AndroidApkIcon />
            Android APK 下载
          </a>
        ) : (
          <button
            type="button"
            onClick={() => setPendingTip("Android APK 安装包即将开放下载，敬请期待")}
            className={apkClass}
          >
            <AndroidApkIcon />
            Android APK 下载
          </button>
        )}
      </div>

      {pendingTip && (
        <p
          role="status"
          className="mt-4 rounded-full border border-[#7b4e2d]/30 bg-[#fffdf7]/90 px-4 py-1 text-xs font-bold text-[#603718]"
        >
          {pendingTip}
        </p>
      )}
    </div>
  );
}

import type { SVGProps } from "react";

type IconProps = SVGProps<SVGSVGElement> & { size?: number };

function Svg({ size = 24, children, ...rest }: IconProps & { children: React.ReactNode }) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={2.4}
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      {...rest}
    >
      {children}
    </svg>
  );
}

export const StarIcon = (p: IconProps) => (
  <Svg {...p} fill="currentColor">
    <polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26" />
  </Svg>
);

export const BookIcon = (p: IconProps) => (
  <Svg {...p}>
    <path d="M2 4h6a4 4 0 0 1 4 4v13a3 3 0 0 0-3-3H2z" fill="currentColor" fillOpacity={0.25} />
    <path d="M22 4h-6a4 4 0 0 0-4 4v13a3 3 0 0 1 3-3h7z" fill="currentColor" fillOpacity={0.25} />
  </Svg>
);

export const CompassIcon = (p: IconProps) => (
  <Svg {...p}>
    <circle cx="12" cy="12" r="10" />
    <polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76" fill="currentColor" />
  </Svg>
);

export const ClockIcon = (p: IconProps) => (
  <Svg {...p}>
    <circle cx="12" cy="12" r="10" />
    <path d="M12 6v6l4 2" />
  </Svg>
);

export const HandIcon = (p: IconProps) => (
  <Svg {...p}>
    <path d="M18 11V6a2 2 0 0 0-4 0" />
    <path d="M14 10V4a2 2 0 0 0-4 0v2" />
    <path d="M10 10.5V6a2 2 0 0 0-4 0v8" />
    <path d="M18 8a2 2 0 1 1 4 0v6a8 8 0 0 1-8 8h-2c-2.8 0-4.5-.86-5.99-2.34l-3.6-3.6a2 2 0 0 1 2.83-2.82L7 15" />
  </Svg>
);

export const PencilIcon = (p: IconProps) => (
  <Svg {...p}>
    <path d="M17 3a2.85 2.83 0 1 1 4 4L7.5 20.5 2 22l1.5-5.5Z" fill="currentColor" fillOpacity={0.25} />
    <path d="m15 5 4 4" />
  </Svg>
);

export const ReviewIcon = (p: IconProps) => (
  <Svg {...p}>
    <path d="M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8" />
    <path d="M3 3v5h5" />
  </Svg>
);

export const TrophyIcon = (p: IconProps) => (
  <Svg {...p}>
    <path d="M6 9H4.5a2.5 2.5 0 0 1 0-5H6" />
    <path d="M18 9h1.5a2.5 2.5 0 0 0 0-5H18" />
    <path d="M4 22h16" />
    <path d="M10 14.66V17c0 .55-.47.98-.97 1.21C7.85 18.75 7 20.24 7 22" />
    <path d="M14 14.66V17c0 .55.47.98.97 1.21C16.15 18.75 17 20.24 17 22" />
    <path d="M18 2H6v7a6 6 0 0 0 12 0V2Z" fill="currentColor" fillOpacity={0.25} />
  </Svg>
);

export const LockIcon = (p: IconProps) => (
  <Svg {...p}>
    <rect x="4" y="11" width="16" height="11" rx="2" fill="currentColor" fillOpacity={0.25} />
    <path d="M8 11V7a4 4 0 0 1 8 0v4" />
  </Svg>
);

export const CheckIcon = (p: IconProps) => (
  <Svg {...p} strokeWidth={3}>
    <path d="M20 6 9 17l-5-5" />
  </Svg>
);

export const FlameIcon = (p: IconProps) => (
  <Svg {...p} fill="currentColor" stroke="none">
    <path d="M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.07-2.14-.22-4.05 2-6 .5 2.5 2 4.9 4 6.5 2 1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.15.43-2.29 1-3a2.5 2.5 0 0 0 2.5 2.5z" />
  </Svg>
);

export const BoltIcon = (p: IconProps) => (
  <Svg {...p} fill="currentColor" stroke="none">
    <path d="M13 2 3 14h9l-1 8 10-12h-9l1-8z" />
  </Svg>
);

export const NotebookIcon = (p: IconProps) => (
  <Svg {...p}>
    <rect x="4" y="2" width="16" height="20" rx="3" />
    <path d="M9 7h7M9 12h7M9 17h4" />
    <path d="M2 7h3M2 12h3M2 17h3" />
  </Svg>
);

export const ArrowDownIcon = (p: IconProps) => (
  <Svg {...p} strokeWidth={3}>
    <path d="M12 5v14" />
    <path d="m19 12-7 7-7-7" />
  </Svg>
);

export const CalendarIcon = (p: IconProps) => (
  <Svg {...p}>
    <rect x="3" y="4" width="18" height="18" rx="3" />
    <path d="M16 2v4M8 2v4M3 10h18" />
  </Svg>
);

export const MapIcon = (p: IconProps) => (
  <Svg {...p}>
    <path d="M14.1 5.55a2 2 0 0 0 1.8 0l3.65-1.83A1 1 0 0 1 21 4.62v12.76a1 1 0 0 1-.55.9l-4.55 2.27a2 2 0 0 1-1.8 0l-4.2-2.1a2 2 0 0 0-1.8 0l-3.65 1.83A1 1 0 0 1 3 19.38V6.62a1 1 0 0 1 .55-.9L8.1 3.45a2 2 0 0 1 1.8 0z" />
    <path d="M15 5.76v15M9 3.24v15" />
  </Svg>
);

export const UserIcon = (p: IconProps) => (
  <Svg {...p}>
    <circle cx="12" cy="8" r="5" />
    <path d="M20 21a8 8 0 0 0-16 0" />
  </Svg>
);

/** 方孔铜钱，顶栏的课程标识。 */
export const CoinIcon = ({ size = 24 }: { size?: number }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" aria-hidden="true">
    <circle cx="12" cy="12" r="10" fill="#FECB4D" stroke="#1c1c15" strokeWidth={2} />
    <rect x="9" y="9" width="6" height="6" rx="1" fill="#fff" stroke="#1c1c15" strokeWidth={1.8} />
  </svg>
);

/** 宝箱节点。开启后箱盖抬起、露出铜钱。 */
export function ChestArt({ open, locked }: { open: boolean; locked: boolean }) {
  const wood = locked ? "#c9c3b8" : "#C98A3D";
  const woodDark = locked ? "#a39d92" : "#8A5A22";
  const band = locked ? "#e5e2db" : "#F6D7B0";
  return (
    <svg width="76" height="68" viewBox="0 0 76 68" aria-hidden="true">
      <ellipse cx="38" cy="63" rx="30" ry="4" fill="#000" opacity={0.12} />
      <rect x="8" y="30" width="60" height="30" rx="5" fill={wood} stroke={woodDark} strokeWidth={3} />
      <rect x="8" y="40" width="60" height="6" fill={woodDark} opacity={0.35} />
      {open ? (
        <>
          <circle cx="30" cy="30" r="7" fill="#FECB4D" stroke="#1c1c15" strokeWidth={2} />
          <rect x="28" y="28" width="4" height="4" fill="#fff" stroke="#1c1c15" strokeWidth={1.3} />
          <circle cx="45" cy="28" r="7" fill="#FECB4D" stroke="#1c1c15" strokeWidth={2} />
          <rect x="43" y="26" width="4" height="4" fill="#fff" stroke="#1c1c15" strokeWidth={1.3} />
          <path d="M8 22 L14 6 H62 L68 22 Z" fill={wood} stroke={woodDark} strokeWidth={3} strokeLinejoin="round" transform="rotate(-14 8 22)" />
        </>
      ) : (
        <path d="M8 30 V20 a8 8 0 0 1 8-8 H60 a8 8 0 0 1 8 8 V30 Z" fill={wood} stroke={woodDark} strokeWidth={3} strokeLinejoin="round" />
      )}
      <rect x="16" y={open ? 30 : 12} width="7" height={open ? 30 : 48} fill={band} opacity={0.9} />
      <rect x="53" y={open ? 30 : 12} width="7" height={open ? 30 : 48} fill={band} opacity={0.9} />
      <circle cx="38" cy="32" r="6" fill={band} stroke={woodDark} strokeWidth={2.5} />
    </svg>
  );
}

export const CloseIcon = (p: IconProps) => (
  <Svg {...p} strokeWidth={3}>
    <path d="M18 6 6 18M6 6l12 12" />
  </Svg>
);

export const ShareIcon = (p: IconProps) => (
  <Svg {...p}>
    <path d="M12 3v12" />
    <path d="m7 8 5-5 5 5" />
    <path d="M5 13v6a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-6" />
  </Svg>
);

export const TargetIcon = (p: IconProps) => (
  <Svg {...p}>
    <circle cx="12" cy="12" r="10" fill="currentColor" fillOpacity={0.2} />
    <circle cx="12" cy="12" r="6" />
    <circle cx="12" cy="12" r="2" fill="currentColor" />
  </Svg>
);

export const TimerIcon = (p: IconProps) => (
  <Svg {...p}>
    <circle cx="12" cy="13" r="8" fill="currentColor" fillOpacity={0.2} />
    <path d="M12 9v4l2.5 2.5" />
    <path d="M10 2h4" />
  </Svg>
);

export const CheckCircleIcon = (p: IconProps) => (
  <Svg {...p} strokeWidth={3}>
    <circle cx="12" cy="12" r="10" fill="currentColor" stroke="none" />
    <path d="m7.5 12.5 3 3 6-6.5" stroke="#fff" />
  </Svg>
);

export const XCircleIcon = (p: IconProps) => (
  <Svg {...p} strokeWidth={3}>
    <circle cx="12" cy="12" r="10" fill="currentColor" stroke="none" />
    <path d="m15 9-6 6M9 9l6 6" stroke="#fff" />
  </Svg>
);

export const ArrowRightIcon = (p: IconProps) => (
  <Svg {...p} strokeWidth={3}>
    <path d="M5 12h14" />
    <path d="m12 5 7 7-7 7" />
  </Svg>
);

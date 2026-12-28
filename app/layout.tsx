import {SupportWidget} from "@/components/support/widget";
import { DeploymentSkewReload } from "@/components/system/deployment-skew-reload";
import type { Metadata } from "next";
import "@fontsource-variable/estedad";
import "./globals.css";
import "./renewal-notice.css";
import "./exam-interaction-fixes.css";

export const metadata: Metadata = {
  metadataBase: new URL("https://nova-academy.ir"),
  title: "نووا | مسیر روشن موفقیت تحصیلی",
  description: "مشاوره تخصصی و منابع معتبر برای دانش‌آموزان پایه دهم تا دوازدهم",
  openGraph: {
    title: "نووا | مسیر روشن موفقیت تحصیلی",
    description: "مشاوره تخصصی و منابع معتبر برای دانش‌آموزان پایه دهم تا دوازدهم",
    url: "https://nova-academy.ir",
    siteName: "آکادمی نووا",
    locale: "fa_IR",
    type: "website",
  },
  alternates: { canonical: "https://nova-academy.ir" },
  icons: {
    icon: [{ url: "/favicon.png", type: "image/png", sizes: "96x96" }],
    shortcut: "/favicon.png",
  },
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <html lang="fa" dir="rtl"><body><DeploymentSkewReload/>{children}<SupportWidget/></body></html>;
}

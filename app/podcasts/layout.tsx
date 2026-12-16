import type { ReactNode } from "react";
import { LandingHeader } from "@/components/landing-header";
import { getRequestUser } from "@/lib/supabase/request-auth";
import { getHeaderAccount } from "@/lib/auth";
import { signOut } from "@/app/dashboard/actions";
import "../landing-approved.css";
import "../mag/magazine-theme.css";
import "../editorial-content.css";
import "./podcasts.css";

export default async function PodcastsLayout({ children }: { children: ReactNode }) {
  const [{ user }, account] = await Promise.all([getRequestUser(), getHeaderAccount()]);
  return <div className="magazine-theme podcasts-theme"><LandingHeader isAuthenticated={Boolean(user)} account={account} signOutAction={signOut} />{children}</div>;
}

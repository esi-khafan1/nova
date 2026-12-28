"use client";
import "./globals.css";
import { TransientError } from "@/components/system/transient-error";
export default function GlobalError(props: { error: Error & { digest?: string }; reset: () => void }) {
  return <html lang="fa" dir="rtl"><body><TransientError {...props}/></body></html>;
}

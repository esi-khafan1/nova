"use client";
import { TransientError } from "@/components/system/transient-error";
export default function AppError(props: { error: Error & { digest?: string }; reset: () => void }) {
  return <TransientError {...props}/>;
}

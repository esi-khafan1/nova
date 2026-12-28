import type { NextConfig } from "next";
import { execSync } from "node:child_process";

// One id per build: behind the load balancer, a browser holding an older build is
// sent a full reload instead of mixing files from two builds (2026-12-28).
function buildId() {
  if (process.env.NEXT_DEPLOYMENT_ID) return process.env.NEXT_DEPLOYMENT_ID;
  try { return execSync("git rev-parse --short=12 HEAD", { stdio: ["ignore", "pipe", "ignore"] }).toString().trim(); }
  catch { return undefined; }
}
const deploymentId = buildId();

const nextConfig: NextConfig = {
  poweredByHeader: false,
  ...(deploymentId ? { deploymentId, generateBuildId: async () => deploymentId } : {}),
  async headers() {
    return [{
      // Email previews run on another origin. Only this public font is shared;
      // authentication routes and API responses keep their existing policy.
      source: "/fonts/estedad-arabic-wght-normal.woff2",
      headers: [
        { key: "Access-Control-Allow-Origin", value: "*" },
        { key: "Content-Type", value: "font/woff2" },
        { key: "Cache-Control", value: "public, max-age=86400" },
      ],
    }, {
      // Self-hosted presence-detection model + wasm; versioned path, safe to cache long.
      source: "/mediapipe/:path*",
      headers: [{ key: "Cache-Control", value: "public, max-age=31536000, immutable" }],
    }];
  },
  experimental: { serverActions: { bodySizeLimit: "6mb" } },
};

export default nextConfig;

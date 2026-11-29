"use client";

import { useEffect, useRef, useState, useCallback } from "react";
import { toPersianDigits } from "@/lib/persian-date";
import { boundedPdfPixelRatio, fitPdfScale } from "@/lib/pdf-canvas";

interface PdfViewport {
  width: number;
  height: number;
}

interface PdfRenderTask {
  promise: Promise<void>;
  cancel: () => void;
}

interface PdfPage {
  getViewport: (options: { scale: number }) => PdfViewport;
  render: (options: {
    canvasContext: CanvasRenderingContext2D;
    viewport: PdfViewport;
    transform?: number[];
  }) => PdfRenderTask;
}

interface PdfDocument {
  numPages: number;
  getPage: (pageNumber: number) => Promise<PdfPage>;
  destroy: () => Promise<void>;
}

interface PdfJsLib {
  GlobalWorkerOptions: {
    workerSrc: string;
  };
  getDocument: (options: {
    data: Uint8Array;
    isEvalSupported?: boolean;
    cMapUrl?: string;
    cMapPacked?: boolean;
    standardFontDataUrl?: string;
  }) => {
    promise: Promise<PdfDocument>;
  };
}

interface WindowWithPdfJs extends Window {
  pdfjsLib?: PdfJsLib;
}

interface PdfViewerProps {
  url: string;
  title?: string;
  className?: string;
  viewOnly?: boolean;
}

export function PdfViewer({ url, title, className = "", viewOnly = false }: PdfViewerProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const scrollRef = useRef<HTMLDivElement>(null);
  const pagesContainerRef = useRef<HTMLDivElement>(null);

  // References to keep track of active pdf instance and rendering tasks
  const pdfDocRef = useRef<PdfDocument | null>(null);
  const renderTasksRef = useRef<Map<number, PdfRenderTask>>(new Map());
  const pageObserverRef = useRef<IntersectionObserver | null>(null);
  const renderGenerationRef = useRef(0);
  const loadGenerationRef = useRef(0);
  const pageNodesRef = useRef<Map<number, HTMLDivElement>>(new Map());
  const blobUrlRef = useRef<string | null>(null);

  // Keep server and client hydration identical. Embedded native PDF is not
  // reliable on mobile browsers (especially iOS and Android WebViews).
  const [viewMode, setViewMode] = useState<"native" | "canvas">("native");
  useEffect(() => {
    if (viewOnly || /Android|iPhone|iPad|iPod/i.test(navigator.userAgent)) setViewMode("canvas");
  }, [viewOnly]);

  const [blobUrl, setBlobUrl] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [numPages, setNumPages] = useState(0);
  const [currentPage, setCurrentPage] = useState(1);
  const [scale, setScale] = useState(1.0);
  const [isFullscreen, setIsFullscreen] = useState(false);

  // Ensure PDF.js script is loaded (using self-hosted local worker and engine)
  const ensurePdfJsLoaded = useCallback(async (): Promise<PdfJsLib | null> => {
    if (typeof window === "undefined") return null;
    const win = window as unknown as WindowWithPdfJs;
    if (win.pdfjsLib) {
      win.pdfjsLib.GlobalWorkerOptions.workerSrc = "/pdfjs/pdf.worker.min.js";
      return win.pdfjsLib;
    }

    return new Promise((resolve, reject) => {
      const existingScript = document.getElementById("pdfjs-lib-script");
      if (existingScript) {
        if (win.pdfjsLib) {
          win.pdfjsLib.GlobalWorkerOptions.workerSrc = "/pdfjs/pdf.worker.min.js";
          resolve(win.pdfjsLib);
          return;
        }
        existingScript.addEventListener("load", () => {
          if (win.pdfjsLib) {
            win.pdfjsLib.GlobalWorkerOptions.workerSrc = "/pdfjs/pdf.worker.min.js";
            resolve(win.pdfjsLib);
          } else {
            existingScript.remove();
            reject(new Error("موتور PDF در دسترس نیست"));
          }
        }, { once: true });
        existingScript.addEventListener("error", () => {
          existingScript.remove();
          reject(new Error("خطا در بارگذاری موتور نمایش PDF"));
        }, { once: true });
        return;
      }

      const script = document.createElement("script");
      script.id = "pdfjs-lib-script";
      script.src = "/pdfjs/pdf.min.js";
      script.async = true;
      script.onload = () => {
        if (win.pdfjsLib) {
          win.pdfjsLib.GlobalWorkerOptions.workerSrc = "/pdfjs/pdf.worker.min.js";
          resolve(win.pdfjsLib);
        } else {
          script.remove();
          reject(new Error("موتور PDF در دسترس نیست"));
        }
      };
      script.onerror = () => { script.remove(); reject(new Error("عدم امکان بارگذاری کتابخانه PDF")); };
      document.head.appendChild(script);
    });
  }, []);

  // Cancel all ongoing render tasks
  const cancelAllRenderTasks = useCallback(() => {
    renderGenerationRef.current += 1;
    pageObserverRef.current?.disconnect();
    pageObserverRef.current = null;
    renderTasksRef.current.forEach((task) => {
      try {
        task.cancel();
      } catch {}
    });
    renderTasksRef.current.clear();
  }, []);

  // One entry per page. The page node is built once per document; zoom only
  // resizes it and swaps in a new bitmap when ready, so nothing flashes blank.
  type PageEntry = { num: number; page: PdfPage; wrapper: HTMLDivElement; canvas: HTMLCanvasElement;
    viewport: PdfViewport; drawnScale: number; token: number; task: PdfRenderTask | null; visible: boolean;
    sharp: HTMLCanvasElement | null; sharpTask: PdfRenderTask | null };
  const entriesRef = useRef<Map<number, PageEntry>>(new Map());
  const scaleRef = useRef(1);
  const sharpTimerRef = useRef<number | null>(null);

  const drawEntry = useCallback(async (e: PageEntry) => {
    const target = scaleRef.current;
    if ((e.drawnScale === target && e.canvas.width) || e.task) return;
    const token = ++e.token;
    const viewport = e.page.getViewport({ scale: target });
    const dpr = boundedPdfPixelRatio(viewport.width, viewport.height, window.devicePixelRatio);
    const fresh = document.createElement("canvas");
    fresh.className = "exam-pdf-page-canvas";
    fresh.width = Math.max(1, Math.round(viewport.width * dpr));
    fresh.height = Math.max(1, Math.round(viewport.height * dpr));
    const ctx = fresh.getContext("2d");
    if (!ctx) { setError("نمایش PDF در این مرورگر امکان‌پذیر نیست."); return; }
    const task = e.page.render({ canvasContext: ctx, viewport, transform: [fresh.width / viewport.width, 0, 0, fresh.height / viewport.height, 0, 0] });
    e.task = task;
    renderTasksRef.current.set(e.num, task);
    try {
      await task.promise;
      if (token !== e.token) { fresh.width = 0; return; }
      fresh.style.width = "100%";
      fresh.style.height = "100%";
      const old = e.canvas;
      e.wrapper.replaceChild(fresh, old);
      old.width = 0; old.height = 0;
      e.canvas = fresh;
      e.drawnScale = target;
    } catch (err: unknown) {
      fresh.width = 0;
      if ((err as { name?: string })?.name !== "RenderingCancelledException") {
        console.error("PDF page render error:", err);
        setError(viewOnly ? `نمایش صفحهٔ ${toPersianDigits(e.num)} انجام نشد.` : `نمایش صفحهٔ ${toPersianDigits(e.num)} انجام نشد. نمای مرورگر یا دریافت فایل را امتحان کن.`);
      }
    } finally {
      if (e.task === task) e.task = null;
      if (renderTasksRef.current.get(e.num) === task) renderTasksRef.current.delete(e.num);
      // A zoom may have landed while this page was drawing.
      if (e.visible && e.drawnScale !== scaleRef.current) void drawEntry(e);
    }
  }, [viewOnly]);

  const clearEntry = useCallback((e: PageEntry) => {
    e.token++;
    e.task?.cancel(); e.task = null;
    e.sharpTask?.cancel(); e.sharpTask = null;
    e.canvas.width = 0; e.canvas.height = 0; e.drawnScale = 0;
    if (e.sharp) { e.sharp.remove(); e.sharp.width = 0; e.sharp = null; }
  }, []);

  // Draw the part of each page that is on screen at full screen density, on top
  // of the page bitmap. Positioned in % so it stays aligned while zooming; the
  // previous one stays until the new one is ready.
  const sharpenVisible = useCallback(() => {
    const scrollEl = scrollRef.current;
    if (!scrollEl) return;
    const view = scrollEl.getBoundingClientRect();
    const density = Math.min(Math.max(window.devicePixelRatio || 1, 1), 3);
    entriesRef.current.forEach((e) => {
      if (!e.visible) return;
      const r = e.wrapper.getBoundingClientRect();
      const left = Math.max(r.left, view.left), right = Math.min(r.right, view.right);
      const top = Math.max(r.top, view.top), bottom = Math.min(r.bottom, view.bottom);
      if (right - left < 4 || bottom - top < 4) return;
      const viewport = e.page.getViewport({ scale: scaleRef.current });
      if (e.drawnScale === scaleRef.current && e.canvas.width / viewport.width >= density * 0.98) return;
      const x = left - r.left, y = top - r.top, w = right - left, h = bottom - top;
      e.sharpTask?.cancel();
      const c = document.createElement("canvas");
      c.className = "exam-pdf-sharp";
      c.width = Math.round(w * density); c.height = Math.round(h * density);
      const ctx = c.getContext("2d");
      if (!ctx) return;
      const task = e.page.render({ canvasContext: ctx, viewport, transform: [density, 0, 0, density, -x * density, -y * density] });
      e.sharpTask = task;
      const forScale = scaleRef.current;
      task.promise.then(() => {
        if (e.sharpTask !== task || forScale !== scaleRef.current || !e.visible) { c.width = 0; return; }
        Object.assign(c.style, { left: `${(x / r.width) * 100}%`, top: `${(y / r.height) * 100}%`, width: `${(w / r.width) * 100}%`, height: `${(h / r.height) * 100}%` });
        e.wrapper.appendChild(c);
        if (e.sharp) { e.sharp.remove(); e.sharp.width = 0; }
        e.sharp = c;
        e.sharpTask = null;
      }).catch(() => { c.width = 0; if (e.sharpTask === task) e.sharpTask = null; });
    });
  }, []);

  const scheduleSharpen = useCallback(() => {
    if (sharpTimerRef.current) window.clearTimeout(sharpTimerRef.current);
    sharpTimerRef.current = window.setTimeout(sharpenVisible, 220);
  }, [sharpenVisible]);

  // Resize every page in place: the old bitmap stretches until the new one is ready.
  const applyScale = useCallback((next: number) => {
    scaleRef.current = next;
    entriesRef.current.forEach((e) => {
      e.viewport = e.page.getViewport({ scale: next });
      e.wrapper.style.width = `${e.viewport.width}px`;
      e.wrapper.style.height = `${e.viewport.height}px`;
      e.sharpTask?.cancel(); e.sharpTask = null;
      if (e.visible) void drawEntry(e);
    });
    scheduleSharpen();
  }, [drawEntry, scheduleSharpen]);

  // Change zoom while keeping the same spot of the same page under the focus
  // point (pinch centre, cursor, or the middle of the viewer for buttons).
  const zoomTo = useCallback((next: number, focusX?: number, focusY?: number) => {
    const scrollEl = scrollRef.current;
    const from = scaleRef.current;
    if (!scrollEl || Math.abs(next - from) < 0.005) return;
    const box = scrollEl.getBoundingClientRect();
    const x = focusX ?? box.left + scrollEl.clientWidth / 2;
    const y = focusY ?? box.top + scrollEl.clientHeight / 2;
    let target: PageEntry | null = null, best = Infinity, fx = 0.5, fy = 0;
    entriesRef.current.forEach((e) => {
      const r = e.wrapper.getBoundingClientRect();
      const d = y < r.top ? r.top - y : y > r.bottom ? y - r.bottom : 0;
      if (d < best) { best = d; target = e; fx = (x - r.left) / r.width; fy = (y - r.top) / r.height; }
    });
    applyScale(next);
    setScale(next);
    const t = target as PageEntry | null;
    if (!t) return;
    const r = t.wrapper.getBoundingClientRect();
    scrollEl.scrollTop += r.top + Math.min(1, Math.max(0, fy)) * r.height - y;
    scrollEl.scrollLeft += r.left + fx * r.width - x;
    // If the viewer is not its own scroll box (it grew with the page), the page scrolls instead.
    const r2 = t.wrapper.getBoundingClientRect();
    const dy = r2.top + Math.min(1, Math.max(0, fy)) * r2.height - y, dx = r2.left + fx * r2.width - x;
    if (Math.abs(dy) > 1 || Math.abs(dx) > 1) window.scrollBy({ top: dy, left: dx, behavior: "instant" as ScrollBehavior });
  }, [applyScale]);

  // PDF pages have different sizes. Observe their placeholders and rasterize
  // near the viewport, not every page at once (mobile memory exhaustion used
  // to leave later pages blank or apparently scrambled).
  const renderAllPages = useCallback(async (pdf: PdfDocument, currentScale: number) => {
    cancelAllRenderTasks();
    const generation = renderGenerationRef.current;
    const container = pagesContainerRef.current;
    if (!container) return;
    container.replaceChildren();
    pageNodesRef.current.clear();
    entriesRef.current.clear();
    scaleRef.current = currentScale;
    const byNode = new Map<Element, PageEntry>();
    const observer = typeof IntersectionObserver !== "undefined"
      ? new IntersectionObserver(entries => {
          for (const entry of entries) {
            const e = byNode.get(entry.target);
            if (!e) continue;
            e.visible = entry.isIntersecting;
            if (entry.isIntersecting) void drawEntry(e);
            else clearEntry(e);
          }
          scheduleSharpen();
        }, { root: scrollRef.current, rootMargin: "600px 0px", threshold: 0 })
      : null;
    pageObserverRef.current = observer;

    for (let pageNum = 1; pageNum <= pdf.numPages; pageNum++) {
      if (generation !== renderGenerationRef.current) return;
      try {
        const page = await pdf.getPage(pageNum);
        if (generation !== renderGenerationRef.current) return;
        const viewport = page.getViewport({ scale: scaleRef.current });
        const pageWrapper = document.createElement("div");
        pageWrapper.id = `pdf-page-${pageNum}`;
        pageWrapper.className = "exam-pdf-page-wrapper";
        pageWrapper.setAttribute("data-page-num", String(pageNum));
        pageWrapper.style.width = `${viewport.width}px`;
        pageWrapper.style.height = `${viewport.height}px`;
        const pageBadge = document.createElement("div");
        pageBadge.className = "exam-pdf-page-badge";
        pageBadge.textContent = `صفحه ${toPersianDigits(pageNum)}`;
        pageWrapper.appendChild(pageBadge);
        const canvas = document.createElement("canvas");
        canvas.className = "exam-pdf-page-canvas";
        canvas.width = 0;
        canvas.height = 0;
        canvas.style.width = "100%";
        canvas.style.height = "100%";
        pageWrapper.appendChild(canvas);
        container.appendChild(pageWrapper);
        pageNodesRef.current.set(pageNum, pageWrapper);
        const e: PageEntry = { num: pageNum, page, wrapper: pageWrapper, canvas, viewport, drawnScale: 0, token: 0, task: null, visible: !observer, sharp: null, sharpTask: null };
        entriesRef.current.set(pageNum, e);
        if (observer) { byNode.set(pageWrapper, e); observer.observe(pageWrapper); }
        else void drawEntry(e);
      } catch (err) {
        if (generation === renderGenerationRef.current) {
          console.error(`Error loading PDF page ${pageNum}:`, err);
          setError(`بارگذاری صفحهٔ ${toPersianDigits(pageNum)} انجام نشد.`);
        }
      }
    }
  }, [cancelAllRenderTasks, drawEntry, clearEntry, scheduleSharpen]);

  // Load PDF Document when URL changes
  const loadPdf = useCallback(async () => {
    if (!url) {
      setLoading(false);
      setError("آدرس فایل سؤالات موجود نیست.");
      return;
    }

    const generation = ++loadGenerationRef.current;
    setLoading(true);
    setError(null);
    cancelAllRenderTasks();

    try {
      // Safely encode URI to handle Persian filenames in URL
      const safeUrl = encodeURI(decodeURI(url));

      // Fetch array buffer to prevent IDM interception and bypass CORS
      const res = await fetch(safeUrl);
      if (!res.ok) throw new Error(`عدم موفقیت در دریافت فایل (${res.status})`);
      const buffer = await res.arrayBuffer();
      if (generation !== loadGenerationRef.current) return;

      // Revoke old blob URL if existing
      if (blobUrlRef.current) {
        URL.revokeObjectURL(blobUrlRef.current);
      }
      const blob = new Blob([buffer], { type: "application/pdf" });
      const newBlobUrl = URL.createObjectURL(blob);
      blobUrlRef.current = newBlobUrl;
      setBlobUrl(newBlobUrl);

      // Load PDF.js with local CMaps and standard fonts for accurate glyph metrics
      const lib = await ensurePdfJsLoaded();
      if (generation !== loadGenerationRef.current) return;
      if (lib) {
        try {
          const loadingTask = lib.getDocument({
            data: new Uint8Array(buffer),
            isEvalSupported: false,
            cMapUrl: "/pdfjs/cmaps/",
            cMapPacked: true,
            standardFontDataUrl: "/pdfjs/standard_fonts/",
          });
          const pdf = await loadingTask.promise;
          if (generation !== loadGenerationRef.current) { void pdf.destroy(); return; }

          pdfDocRef.current = pdf;
          setNumPages(pdf.numPages);
          setCurrentPage(1);

          // Use this PDF's real page width, not a hard-coded A4 width.
          const firstPage = await pdf.getPage(1);
          const pageWidth = firstPage.getViewport({ scale: 1 }).width;
          const initialScale = fitPdfScale(pageWidth, containerRef.current?.clientWidth ?? 0);
          setScale(initialScale);
        } catch (pdfErr) {
          if (generation !== loadGenerationRef.current) return;
          console.warn("PDF.js parse warning:", pdfErr);
          setError(viewOnly ? "نمایش این فایل در مرورگر انجام نشد." : "نمایش این فایل در مرورگر انجام نشد. فایل اصلی را مستقیماً باز یا دریافت کن.");
        }
      } else {
        setError(viewOnly ? "موتور نمایش PDF در دسترس نیست." : "موتور نمایش PDF در دسترس نیست. فایل اصلی را مستقیماً باز یا دریافت کن.");
      }

      setLoading(false);
    } catch (err: unknown) {
      if (generation !== loadGenerationRef.current) return;
      console.error("PDF Load Error:", err);
      const message =
        err instanceof Error ? err.message : "خطا در بارگذاری دفترچه سؤالات.";
      setError(message);
      setLoading(false);
    }
  }, [url, ensurePdfJsLoaded, cancelAllRenderTasks, viewOnly]);

  useEffect(() => {
    loadPdf();
    return () => {
      loadGenerationRef.current += 1;
      cancelAllRenderTasks();
      if (pdfDocRef.current) {
        try {
          pdfDocRef.current.destroy();
        } catch {}
      }
      if (blobUrlRef.current) {
        URL.revokeObjectURL(blobUrlRef.current);
        blobUrlRef.current = null;
      }
    };
  }, [loadPdf, cancelAllRenderTasks]);

  // Handle re-rendering when scale changes in canvas mode
  // Build the pages once per document; later zooms resize them in place.
  const builtForRef = useRef<PdfDocument | null>(null);
  useEffect(() => {
    if (viewMode === "canvas" && pdfDocRef.current && !loading) {
      if (builtForRef.current === pdfDocRef.current && pagesContainerRef.current?.childElementCount) { if (scaleRef.current !== scale) applyScale(scale); }
      else { builtForRef.current = pdfDocRef.current; void renderAllPages(pdfDocRef.current, scale); }
    } else if (viewMode === "native") {
      builtForRef.current = null;
      cancelAllRenderTasks();
    }
  }, [scale, loading, viewMode, renderAllPages, applyScale, cancelAllRenderTasks]);

  // Pinch (two fingers) and ctrl+wheel / trackpad pinch zoom inside the viewer.
  // During the gesture the pages are scaled with CSS; on release the pages are
  // resized and re-drawn at the new size, keeping the pinch point in place.
  useEffect(() => {
    if (viewMode !== "canvas") return;
    const scrollEl = scrollRef.current;
    const stream = pagesContainerRef.current;
    if (!scrollEl || !stream) return;
    const clamp = (v: number) => Math.min(4, Math.max(0.5, v));
    let startDist = 0, ratio = 1, fx = 0, fy = 0;
    const dist = (t: TouchList) => Math.hypot(t[0].clientX - t[1].clientX, t[0].clientY - t[1].clientY);
    const commit = (r: number, focusX: number, focusY: number) => {
      stream.style.transform = ""; stream.style.transformOrigin = "";
      zoomTo(clamp(+(scaleRef.current * r).toFixed(3)), focusX, focusY);
    };
    const onStart = (ev: TouchEvent) => {
      if (ev.touches.length !== 2) return;
      startDist = dist(ev.touches); ratio = 1;
      fx = (ev.touches[0].clientX + ev.touches[1].clientX) / 2;
      fy = (ev.touches[0].clientY + ev.touches[1].clientY) / 2;
      const sr = stream.getBoundingClientRect();
      stream.style.transformOrigin = `${fx - sr.left}px ${fy - sr.top}px`;
    };
    const onMove = (ev: TouchEvent) => {
      if (ev.touches.length !== 2 || !startDist) return;
      ev.preventDefault();
      ratio = clamp(scaleRef.current * dist(ev.touches) / startDist) / scaleRef.current;
      stream.style.transform = `scale(${ratio})`;
    };
    const onEnd = (ev: TouchEvent) => {
      if (!startDist || ev.touches.length >= 2) return;
      startDist = 0;
      commit(ratio, fx, fy);
    };
    let wheelRatio = 1, wheelTimer: number | null = null, wx = 0, wy = 0;
    const onWheel = (ev: WheelEvent) => {
      if (!ev.ctrlKey) return;
      ev.preventDefault();
      if (wheelRatio === 1) {
        wx = ev.clientX; wy = ev.clientY;
        const sr = stream.getBoundingClientRect();
        stream.style.transformOrigin = `${wx - sr.left}px ${wy - sr.top}px`;
      }
      wheelRatio = clamp(scaleRef.current * wheelRatio * Math.exp(-ev.deltaY / 200)) / scaleRef.current;
      stream.style.transform = `scale(${wheelRatio})`;
      if (wheelTimer) window.clearTimeout(wheelTimer);
      wheelTimer = window.setTimeout(() => { const r = wheelRatio; wheelRatio = 1; commit(r, wx, wy); }, 180);
    };
    const onScroll = () => scheduleSharpen();
    const stopGesture = (ev: Event) => ev.preventDefault();
    scrollEl.addEventListener("gesturestart", stopGesture);
    scrollEl.addEventListener("touchstart", onStart, { passive: true });
    scrollEl.addEventListener("touchmove", onMove, { passive: false });
    scrollEl.addEventListener("touchend", onEnd, { passive: true });
    scrollEl.addEventListener("touchcancel", onEnd, { passive: true });
    scrollEl.addEventListener("wheel", onWheel, { passive: false });
    scrollEl.addEventListener("scroll", onScroll, { passive: true });
    return () => {
      scrollEl.removeEventListener("touchstart", onStart);
      scrollEl.removeEventListener("touchmove", onMove);
      scrollEl.removeEventListener("touchend", onEnd);
      scrollEl.removeEventListener("touchcancel", onEnd);
      scrollEl.removeEventListener("wheel", onWheel);
      scrollEl.removeEventListener("scroll", onScroll);
      scrollEl.removeEventListener("gesturestart", stopGesture);
      if (wheelTimer) window.clearTimeout(wheelTimer);
    };
  }, [viewMode, loading, zoomTo, scheduleSharpen]);

  // Track active page while scrolling in canvas mode
  useEffect(() => {
    if (viewMode !== "canvas") return;
    const scrollEl = scrollRef.current;
    if (!scrollEl) return;

    const handleScroll = () => {
      const scrollTop = scrollEl.scrollTop;
      const scrollCenter = scrollTop + scrollEl.clientHeight / 3;

      let activePage = 1;
      for (const [pageNum, node] of pageNodesRef.current.entries()) {
        if (node.offsetTop <= scrollCenter) {
          activePage = pageNum;
        }
      }
      setCurrentPage(activePage);
    };

    scrollEl.addEventListener("scroll", handleScroll, { passive: true });
    return () => scrollEl.removeEventListener("scroll", handleScroll);
  }, [viewMode]);

  // Jump to specific page
  const scrollToPage = (pageNum: number) => {
    const node = pageNodesRef.current.get(pageNum);
    if (node && scrollRef.current) {
      scrollRef.current.scrollTo({
        top: node.offsetTop - 16,
        behavior: "smooth",
      });
      setCurrentPage(pageNum);
    }
  };

  // Zoom controls
  const handleZoomIn = () => {
    zoomTo(Math.min(4, +(scaleRef.current * 1.25).toFixed(2)));
  };

  const handleZoomOut = () => {
    zoomTo(Math.max(0.5, +(scaleRef.current / 1.25).toFixed(2)));
  };

  const handleFitWidth = async () => {
    if (!pdfDocRef.current) return;
    const page = await pdfDocRef.current.getPage(currentPage);
    const pageWidth = page.getViewport({ scale: 1 }).width;
    const fit = fitPdfScale(pageWidth, containerRef.current?.clientWidth ?? 0);
    if (viewMode === "canvas" && entriesRef.current.size) zoomTo(fit); else setScale(fit);
  };

  // Fullscreen toggle
  const toggleFullscreen = () => {
    if (!containerRef.current) return;

    if (!document.fullscreenElement) {
      containerRef.current
        .requestFullscreen()
        .then(() => setIsFullscreen(true))
        .catch(() => {});
    } else {
      document.exitFullscreen().then(() => setIsFullscreen(false)).catch(() => {});
    }
  };

  useEffect(() => {
    const handleFsChange = () => {
      setIsFullscreen(Boolean(document.fullscreenElement));
    };
    document.addEventListener("fullscreenchange", handleFsChange);
    return () => document.removeEventListener("fullscreenchange", handleFsChange);
  }, []);

  return (
    <div
      ref={containerRef}
      className={`exam-pdf-custom-viewer ${isFullscreen ? "is-fullscreen" : ""} ${className}`}
    >
      {/* Viewer Toolbar */}
      <div className="exam-pdf-toolbar">
        {/* View Mode Switcher (Native vs Canvas) */}
        {!viewOnly && <div className="exam-pdf-tools-cluster">
          <div className="exam-pdf-view-switch" role="group" aria-label="حالت نمایش دفترچه">
            <button
              type="button"
              className={`exam-pdf-view-switch-btn ${viewMode === "native" ? "is-active" : ""}`}
              onClick={() => setViewMode("native")}
              title="نمایش با موتور اصلی مرورگر (کیفیت اصلی و بدون به‌هم‌ریختگی)"
            >
              🗔 نمای مرورگر (اصلی)
            </button>
            <button
              type="button"
              className={`exam-pdf-view-switch-btn ${viewMode === "canvas" ? "is-active" : ""}`}
              onClick={() => {
                setViewMode("canvas");

              }}
              title="نمایش اسکرول متوالی وب"
            >
              📜 نمای متوالی وب
            </button>
          </div>
        </div>}

        {/* Page Nav (Only in Canvas Mode) */}
        {viewMode === "canvas" && (
          <div className="exam-pdf-tools-cluster">
            <button
              type="button"
              className="exam-pdf-btn"
              onClick={() => scrollToPage(currentPage - 1)}
              disabled={currentPage <= 1 || loading}
              title="صفحه قبلی"
            >
              قبلی
            </button>
            <span className="exam-pdf-page-counter">
              صفحه <strong>{toPersianDigits(currentPage)}</strong> از{" "}
              <strong>{toPersianDigits(numPages || 1)}</strong>
            </span>
            <button
              type="button"
              className="exam-pdf-btn"
              onClick={() => scrollToPage(currentPage + 1)}
              disabled={currentPage >= numPages || loading}
              title="صفحه بعدی"
            >
              بعدی
            </button>
          </div>
        )}

        {/* Title indicator if provided */}
        {title && (
          <span className="exam-pdf-title-badge" title={title}>
            {title}
          </span>
        )}

        {/* Zoom Controls (Only in Canvas Mode) */}
        {viewMode === "canvas" && (
          <div className="exam-pdf-tools-cluster">
            <button
              type="button"
              className="exam-pdf-btn icon-only"
              onClick={handleZoomOut}
              disabled={scale <= 0.5 || loading}
              title="کوچک‌نمایی (−)"
            >
              −
            </button>
            <button
              type="button"
              className="exam-pdf-btn zoom-btn"
              onClick={handleFitWidth}
              disabled={loading}
              title="تنظیم عرض صفحه"
            >
              {toPersianDigits(Math.round(scale * 100))}٪
            </button>
            <button
              type="button"
              className="exam-pdf-btn icon-only"
              onClick={handleZoomIn}
              disabled={scale >= 4 || loading}
              title="بزرگ‌نمایی (+)"
            >
              +
            </button>
          </div>
        )}

        {/* Action Controls */}
        <div className="exam-pdf-tools-cluster">
          <button
            type="button"
            className="exam-pdf-btn icon-only"
            onClick={toggleFullscreen}
            title={isFullscreen ? "خروج از تمام‌صفحه" : "مشاهده تمام‌صفحه"}
          >
            {isFullscreen ? "✕ خروج" : "⛶ تمام‌صفحه"}
          </button>
          {!viewOnly && <a
            href={blobUrl || url}
            download={title ? `${title}.pdf` : "booklet.pdf"}
            target="_blank"
            rel="noopener noreferrer"
            className="exam-pdf-btn direct-link"
            title="دانلود یا باز کردن مستقیم فایل PDF"
          >
            دانلود PDF
          </a>}
        </div>
      </div>

      {/* Main Content Area */}
      {loading && (
        <div className="exam-pdf-loading-overlay">
          <div className="exam-pdf-spinner" />
          <span>در حال بارگذاری دفترچه سؤالات...</span>
        </div>
      )}

      {error && (
        <div className="exam-pdf-error-overlay">
          <span className="exam-pdf-error-icon">⚠️</span>
          <p>{error}</p>
          <div className="exam-pdf-error-buttons">
            <button type="button" className="button" onClick={loadPdf}>
              تلاش مجدد
            </button>
            {!viewOnly && <a
              href={url}
              target="_blank"
              rel="noopener noreferrer"
              className="button secondary"
            >
              باز کردن مستقیم فایل PDF
            </a>}
          </div>
        </div>
      )}

      {/* Native PDF is an optional fallback: some browsers have no inline PDF viewer. */}
      {!viewOnly && !loading && !error && viewMode === "native" && blobUrl && (
        <div className="exam-pdf-native-wrapper">
          <iframe
            src={blobUrl}
            className="exam-pdf-native-iframe"
            title={title || "دفترچه سؤالات آزمون"}
          />
        </div>
      )}

      {/* Mode 2: Continuous Scroll Web Canvas Viewer */}
      {!loading && !error && viewMode === "canvas" && (
        <div ref={scrollRef} className="exam-pdf-scroll-viewport">
          <div ref={pagesContainerRef} className="exam-pdf-pages-stream" />
        </div>
      )}
    </div>
  );
}

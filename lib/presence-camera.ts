// Browser-only: on-device person check from the front camera with MediaPipe.
// Model and wasm files are self-hosted under /mediapipe/<version>/ so no
// third-party CDN is needed. Frames never leave the device.
import type { FaceDetector, ObjectDetector } from "@mediapipe/tasks-vision";

const BASE = "/mediapipe/1.4.0";

export type PresenceCamera = { video: HTMLVideoElement; seen(): boolean; close(): void };

export async function openPresenceCamera(video: HTMLVideoElement): Promise<PresenceCamera> {
  if (!navigator.mediaDevices?.getUserMedia) throw new Error("camera_unsupported");
  const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "user", width: { ideal: 320 }, height: { ideal: 240 } }, audio: false });
  let face: FaceDetector | null = null;
  let person: ObjectDetector | null = null;
  try {
    video.srcObject = stream; video.muted = true; video.playsInline = true;
    await video.play();
    const vision = await import("@mediapipe/tasks-vision");
    const files = await vision.FilesetResolver.forVisionTasks(BASE);
    face = await vision.FaceDetector.createFromOptions(files, {
      baseOptions: { modelAssetPath: `${BASE}/blaze_face_short_range.tflite`, delegate: "CPU" }, runningMode: "VIDEO", minDetectionConfidence: 0.4,
    });
    // A head bent over a book often hides the face; a person box still shows.
    person = await vision.ObjectDetector.createFromOptions(files, {
      baseOptions: { modelAssetPath: `${BASE}/efficientdet_lite0.tflite`, delegate: "CPU" }, runningMode: "VIDEO", categoryAllowlist: ["person"], scoreThreshold: 0.35, maxResults: 1,
    });
  } catch (error) {
    stream.getTracks().forEach(track => track.stop()); face?.close(); person?.close();
    throw error;
  }
  let last = 0;
  return {
    video,
    seen() {
      const live = stream.getVideoTracks().some(track => track.readyState === "live");
      if (!live) throw new Error("camera_ended");
      if (video.readyState < 2) return true; // no frame yet: never count as away
      const at = Math.max(performance.now(), last + 1); last = at;
      if (face!.detectForVideo(video, at).detections.length) return true;
      return person!.detectForVideo(video, at + 0.5).detections.length > 0;
    },
    close() { stream.getTracks().forEach(track => track.stop()); video.srcObject = null; face?.close(); person?.close(); },
  };
}

// Browser-only: on-device check that the student is seated at the desk, from
// the front camera with MediaPipe's face detector. Seated = a face is in the
// frame; standing up takes the face out of a laptop/phone camera's view (a
// body-only "person" check kept seeing a standing student, so it is not used).
// Model and wasm are self-hosted under /mediapipe/<version>/ (no third-party
// CDN). Frames never leave the device.
import type { FaceDetector } from "@mediapipe/tasks-vision";

const BASE = "/mediapipe/1.4.0";

export type PresenceCamera = { video: HTMLVideoElement; seen(): boolean; close(): void };

export async function openPresenceCamera(video: HTMLVideoElement): Promise<PresenceCamera> {
  if (!navigator.mediaDevices?.getUserMedia) throw new Error("camera_unsupported");
  const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "user", width: { ideal: 320 }, height: { ideal: 240 } }, audio: false });
  let face: FaceDetector | null = null;
  try {
    video.srcObject = stream; video.muted = true; video.playsInline = true;
    await video.play();
    const vision = await import("@mediapipe/tasks-vision");
    const files = await vision.FilesetResolver.forVisionTasks(BASE);
    // 0.5 rejects walls and posters; a face tilted over a book still passes.
    face = await vision.FaceDetector.createFromOptions(files, {
      baseOptions: { modelAssetPath: `${BASE}/blaze_face_short_range.tflite`, delegate: "CPU" }, runningMode: "VIDEO", minDetectionConfidence: 0.5,
    });
  } catch (error) {
    stream.getTracks().forEach(track => track.stop()); face?.close();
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
      return face!.detectForVideo(video, at).detections.length > 0;
    },
    close() { stream.getTracks().forEach(track => track.stop()); video.srcObject = null; face?.close(); },
  };
}

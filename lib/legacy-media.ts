// Old ImageKit file addresses -> the same file in Nova's own storage in Iran
// (bucket "media"). Used where stored content still holds an ImageKit link.
const MEDIA_BASE = `${(process.env.NEXT_PUBLIC_SUPABASE_URL || "https://api.nova-academy.ir").replace(/\/$/, "")}/storage/v1/object/public/media/`;
const legacy: Record<string, string> = {
  "https://ik.imagekit.io/2936832/nova/podcasts/audio/Toro_Didam_Yeho_Delam_Rikht_UpMusics_bFhdiAQpv.mp3": "2936832/nova/podcasts/audio/Rikht_UpMusics_bFhdiAQpv-d33217597a.mp3",
  "https://ik.imagekit.io/2936832/nova/podcasts/audio/__درسا_اطمینان__2B76TQ9i8.m4a": "2936832/nova/podcasts/audio/2B76TQ9i8-9a211e64ae.m4a",
  "https://ik.imagekit.io/2936832/nova/podcasts/audio/audio_2026-10-10_20-41-32_-Ykt9eDi1.ogg": "2936832/nova/podcasts/audio/10-10_20-41-32_-Ykt9eDi1-fddb75321f.ogg",
  "https://ik.imagekit.io/2936832/nova/podcasts/audio/تست_روتین_Vf1_DIaSA.m4a": "2936832/nova/podcasts/audio/Vf1_DIaSA-c9982731c2.m4a",
  "https://ik.imagekit.io/2936832/nova/podcasts/audio/چجوری_از_فیلم_های_آموزشی_خوب_استفاده_کنیم___C7h_DNglN.m4a": "2936832/nova/podcasts/audio/C7h_DNglN-749b69f8ac.m4a",
  "https://ik.imagekit.io/2936832/nova/podcasts/audio/چطور_مرور_کنیم___AMrw8dopo.m4a": "2936832/nova/podcasts/audio/AMrw8dopo-c185799481.m4a",
  "https://ik.imagekit.io/2936832/nova/podcasts/audio/چطور_گوشی_رو_کنترل_کنیم___RITw6xF2_.m4a": "2936832/nova/podcasts/audio/RITw6xF2-7edd26cf35.m4a",
  "https://ik.imagekit.io/2936832/nova/resources/1000074916_oHXv_hDxk.jpg": "2936832/nova/resources/1000074916_oHXv_hDxk-1a9d274d8e.jpg",
  "https://ik.imagekit.io/2936832/nova/resources/1000074917_foNwuDJ9C.jpg": "2936832/nova/resources/1000074917_foNwuDJ9C-c9dc539865.jpg",
  "https://ik.imagekit.io/2936832/nova/resources/1000075322_229XEDAw-.png": "2936832/nova/resources/1000075322_229XEDAw-3e86d9ae0f.png",
  "https://ik.imagekit.io/2936832/nova/resources/1000075323_33l2Vg2Ya.png": "2936832/nova/resources/1000075323_33l2Vg2Ya-2df5d3a90c.png",
  "https://ik.imagekit.io/2936832/nova/resources/4CB97AE0-B166-4372-BDA0-17DC13DAC02B_9Pbp-1Rtz.png": "2936832/nova/resources/0-17DC13DAC02B_9Pbp-1Rtz-e01175c832.png",
  "https://ik.imagekit.io/2936832/nova/resources/5A21AC29-7998-46DD-8C0A-0825EC97B70D_wRZuBdoWR.png": "2936832/nova/resources/A-0825EC97B70D_wRZuBdoWR-72ba0ea1fb.png",
  "https://ik.imagekit.io/2936832/nova/resources/91651AAF-4D31-46C7-BE63-733BF5CF2749_42XRzyMhP.png": "2936832/nova/resources/3-733BF5CF2749_42XRzyMhP-74c377290e.png",
  "https://ik.imagekit.io/2936832/nova/resources/Dreamy_Moonlit_Sleep_Sanctuary_hscpVjAhK.png": "2936832/nova/resources/leep_Sanctuary_hscpVjAhK-b4d417f8c5.png",
  "https://ik.imagekit.io/2936832/nova/resources/Farhangian_University_Interview_Desk_3C7M5k4I6.png": "2936832/nova/resources/Interview_Desk_3C7M5k4I6-2bbcb3cf98.png",
  "https://ik.imagekit.io/2936832/nova/resources/IMG_6785_SbDvNSRfq.jpeg": "2936832/nova/resources/IMG_6785_SbDvNSRfq-43898719f3.jpeg",
  "https://ik.imagekit.io/2936832/nova/resources/Moonlit_NOVA_Sleep_Sanctuary_-lbJR-BYp5.png": "2936832/nova/resources/eep_Sanctuary_-lbJR-BYp5-d3905911d8.png",
  "https://ik.imagekit.io/2936832/nova/resources/NOVA_Education_Results_Announcement__1__qfroEmQXV.png": "2936832/nova/resources/nouncement__1__qfroEmQXV-b4c29b8e21.png",
  "https://ik.imagekit.io/2936832/nova/resources/NOVA_Fitness_Stretching_in_Sunlit_Studio_rOolZv2-Q.png": "2936832/nova/resources/_Sunlit_Studio_rOolZv2-Q-11019fd6a8.png",
  "https://ik.imagekit.io/2936832/nova/resources/NOVA_Student_Study_with_AI_Brain_oMJs-cVHE1.png": "2936832/nova/resources/with_AI_Brain_oMJs-cVHE1-21414f9caf.png",
  "https://ik.imagekit.io/2936832/nova/resources/NOVA_Time-Focused_Study_Space_Qe93up5Ld.png": "2936832/nova/resources/ed_Study_Space_Qe93up5Ld-402ab1c13f.png",
  "https://ik.imagekit.io/2936832/nova/resources/Registration_Deadline__Aban_1_FMEKuWL4O.png": "2936832/nova/resources/adline__Aban_1_FMEKuWL4O-e3154803f8.png",
  "https://ik.imagekit.io/2936832/nova/resources/Screenshot_2026-10-22_173247_iW7qb8sLf.png": "2936832/nova/resources/6-10-22_173247_iW7qb8sLf-5e29d8817c.png",
  "https://ik.imagekit.io/2936832/nova/resources/Screenshot_2026-10-22_173427_x6WlX1w3n.png": "2936832/nova/resources/6-10-22_173427_x6WlX1w3n-50d5930daa.png",
  "https://ik.imagekit.io/2936832/nova/resources/nova-analysis-exam_0oRJKGTzp.jpg": "2936832/nova/resources/-analysis-exam_0oRJKGTzp-0eb259c021.jpg",
  "https://ik.imagekit.io/2936832/nova/resources/nova-exam-anxiety_rvjmVEWhx.jpg": "2936832/nova/resources/a-exam-anxiety_rvjmVEWhx-4c56f67c54.jpg",
  "https://ik.imagekit.io/2936832/nova/resources/nova-phone-focus_0YhxDDuS_J.jpg": "2936832/nova/resources/a-phone-focus_0YhxDDuS_J-54dbd8af4f.jpg",
  "https://ik.imagekit.io/2936832/nova/resources/nova-seven-day-plan_EOyHRQU9a.jpg": "2936832/nova/resources/seven-day-plan_EOyHRQU9a-6655698c29.jpg",
  "https://ik.imagekit.io/2936832/nova/resources/photo_2026-10-23_20-50-54_ajcG1aWOv.jpg": "2936832/nova/resources/10-23_20-50-54_ajcG1aWOv-eabd73caac.jpg"
};

export function localMediaUrl<T extends string | null | undefined>(value: T): T {
  if (typeof value !== "string" || !value.startsWith("https://ik.imagekit.io/")) return value;
  const key = legacy[value] ?? legacy[value.split("?")[0]];
  return (key ? MEDIA_BASE + encodeURI(key) : value) as T;
}

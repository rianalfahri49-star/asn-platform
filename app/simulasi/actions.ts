"use server";

import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";

export type RawExamAnswer = {
  question_id: string;
  answer: string | null;
  is_marked: boolean;
};

export type ExamSubmissionResult =
  | { success: true; result: { attempt_id: string; total_questions: number; correct_answers: number; score: number } }
  | { success: false; error: string; retryable: boolean };

export async function submitExamAction(
  answers: RawExamAnswer[],
  durationSeconds: number,
  title = "Simulasi CAT SKD",
  category = "SKD"
): Promise<ExamSubmissionResult> {
  try {
    if (!Array.isArray(answers) || answers.length < 1 || answers.length > 110) {
      return { success: false, error: "Daftar jawaban tidak valid.", retryable: true };
    }

    const valid = answers.every((item) =>
      item &&
      typeof item.question_id === "string" &&
      /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(item.question_id) &&
      (item.answer === null || ["A", "B", "C", "D", "E"].includes(item.answer)) &&
      typeof item.is_marked === "boolean"
    );
    if (!valid || new Set(answers.map((item) => item.question_id)).size !== answers.length) {
      return { success: false, error: "Format jawaban tidak valid.", retryable: true };
    }

    if (typeof title !== "string" || !title.trim() || title.length > 120 ||
        !["SKD", "TWK", "TIU", "TKP"].includes(category)) {
      return { success: false, error: "Informasi sesi ujian tidak valid.", retryable: true };
    }

    const duration = Number.isInteger(durationSeconds)
      ? Math.min(6600, Math.max(0, durationSeconds))
      : null;
    if (duration === null) {
      return { success: false, error: "Durasi ujian tidak valid.", retryable: true };
    }

    const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
    const key = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
    if (!url || !key) {
      return { success: false, error: "Konfigurasi database belum tersedia.", retryable: true };
    }

    const cookieStore = await cookies();
    const supabase = createServerClient(url, key, {
      cookies: {
        getAll() {
          return cookieStore.getAll();
        },
        setAll(cookiesToSet) {
          try {
            cookiesToSet.forEach(({ name, value, options }) => {
              cookieStore.set(name, value, options);
            });
          } catch {
            // Cookie writes can be unavailable in a Server Component context.
          }
        },
      },
    });

    const { data: authData, error: authError } = await supabase.auth.getUser();
    if (authError || !authData.user) {
      return { success: false, error: "Silakan masuk untuk menyimpan hasil ujian.", retryable: true };
    }

    const { data, error } = await supabase.rpc("submit_exam_attempt", {
      p_title: title.trim(),
      p_category: category,
      p_answers: answers,
      p_duration_seconds: duration,
    });

    if (error) {
      // SQLSTATE/PostgREST errors are definite server rejections; transport errors are ambiguous.
      const definiteRejection = typeof error.code === "string" && /^[0-9A-Z]{5}$/.test(error.code);
      return {
        success: false,
        error: definiteRejection
          ? "Server menolak penyimpanan. Periksa sesi dan jawaban, lalu coba lagi."
          : "Status penyimpanan belum dapat dipastikan. Jangan kirim ulang dulu; periksa riwayat akun atau hubungi admin.",
        retryable: definiteRejection,
      };
    }

    const row = Array.isArray(data) ? data[0] : data;
    if (!row) {
      return { success: false, error: "Server tidak mengembalikan hasil ujian. Status penyimpanan belum dapat dipastikan; periksa riwayat akun sebelum mengirim ulang.", retryable: false };
    }

    return {
      success: true,
      result: {
        attempt_id: row.attempt_id,
        total_questions: row.total_questions,
        correct_answers: row.correct_answers,
        score: row.score,
      },
    };
  } catch {
    return { success: false, error: "Koneksi terputus saat mengumpulkan ujian. Status penyimpanan belum dapat dipastikan; periksa riwayat akun sebelum mengirim ulang.", retryable: false };
  }
}


export type ExamReviewItem = {
  question_id: string;
  category: string;
  topic: string;
  question: string;
  options: string[];
  selected_answer: string | null;
  correct_answer: string;
  explanation: string;
  selected_score: number;
};

export type ExamReviewResult =
  | { success: true; items: ExamReviewItem[] }
  | { success: false; error: string };

export async function getExamReviewAction(attemptId: string): Promise<ExamReviewResult> {
  try {
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(attemptId)) {
      return { success: false, error: "ID hasil ujian tidak valid." };
    }

    const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
    const key = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
    if (!url || !key) return { success: false, error: "Konfigurasi database belum tersedia." };

    const cookieStore = await cookies();
    const supabase = createServerClient(url, key, {
      cookies: {
        getAll() {
          return cookieStore.getAll();
        },
        setAll(cookiesToSet) {
          try {
            cookiesToSet.forEach(({ name, value, options }) => cookieStore.set(name, value, options));
          } catch {
            // Cookie writes can be unavailable in a Server Component context.
          }
        },
      },
    });

    const { data: authData, error: authError } = await supabase.auth.getUser();
    if (authError || !authData.user) return { success: false, error: "Silakan masuk untuk melihat pembahasan." };

    const { data, error } = await supabase.rpc("get_exam_review", { p_attempt_id: attemptId });
    if (error) {
      console.error("get_exam_review failed:", error.message);
      return { success: false, error: "Pembahasan belum dapat dimuat." };
    }

    return { success: true, items: (data || []) as ExamReviewItem[] };
  } catch (error) {
    console.error("getExamReviewAction unexpected error:", error);
    return { success: false, error: "Terjadi kesalahan saat memuat pembahasan." };
  }
}


export type ExamSessionSnapshot = {
  session_id: string;
  question_ids: string[];
  answers: RawExamAnswer[];
  started_at: string;
  deadline_at: string;
  status: "in_progress" | "submitted";
  attempt_id: string | null;
};

type SessionActionResult<T> =
  | { success: true; data: T }
  | { success: false; error: string };

async function getAuthenticatedSupabase() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !key) throw new Error("Konfigurasi database belum tersedia.");
  const cookieStore = await cookies();
  const client = createServerClient(url, key, {
    cookies: {
      getAll() { return cookieStore.getAll(); },
      setAll(cookiesToSet) {
        try {
          cookiesToSet.forEach(({ name, value, options }) => cookieStore.set(name, value, options));
        } catch {
          // Cookie writes can be unavailable in a Server Component context.
        }
      },
    },
  });
  const { data, error } = await client.auth.getUser();
  if (error || !data.user) throw new Error("Silakan masuk untuk melanjutkan simulasi.");
  return client;
}

export async function startExamSessionAction(questionIds: string[]): Promise<SessionActionResult<{
  session_id: string; started_at: string; deadline_at: string; question_ids: string[]; answers: RawExamAnswer[];
}>> {
  try {
    if (!Array.isArray(questionIds) || questionIds.length < 1 || questionIds.length > 110 ||
        questionIds.some((id) => typeof id !== "string" || !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(id)) ||
        new Set(questionIds).size !== questionIds.length) {
      return { success: false, error: "Daftar soal tidak valid." };
    }
    const supabase = await getAuthenticatedSupabase();
    const { data, error } = await supabase.rpc("start_exam_session", { p_question_ids: questionIds });
    if (error) return { success: false, error: "Sesi ujian gagal dimulai. Silakan coba kembali." };
    const row = Array.isArray(data) ? data[0] : data;
    if (!row?.session_id || !row?.deadline_at) return { success: false, error: "Server tidak mengembalikan sesi ujian." };
    const { data: activeData, error: activeError } = await supabase.rpc("get_active_exam_session");
    if (activeError) return { success: false, error: "Sesi dibuat, tetapi snapshot jawaban belum dapat dibaca. Muat ulang halaman untuk memulihkannya." };
    const activeRow = Array.isArray(activeData) ? activeData[0] : activeData;
    const answers = activeRow?.session_id === row.session_id && Array.isArray(activeRow.answers)
      ? activeRow.answers as RawExamAnswer[]
      : [];
    return { success: true, data: { ...row, answers } };
  } catch (error) {
    return { success: false, error: error instanceof Error ? error.message : "Sesi ujian gagal dimulai." };
  }
}

export async function saveExamSessionAction(sessionId: string, answers: RawExamAnswer[]): Promise<SessionActionResult<{ saved_at: string; deadline_at: string }>> {
  try {
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(sessionId) ||
        !Array.isArray(answers) || answers.length < 1 || answers.length > 110) {
      return { success: false, error: "Data penyimpanan sesi tidak valid." };
    }
    const supabase = await getAuthenticatedSupabase();
    const { data, error } = await supabase.rpc("save_exam_session", { p_session_id: sessionId, p_answers: answers });
    if (error) return { success: false, error: "Jawaban belum tersimpan. Periksa koneksi sebelum melanjutkan." };
    const row = Array.isArray(data) ? data[0] : data;
    if (!row?.saved_at) return { success: false, error: "Server belum mengonfirmasi penyimpanan jawaban." };
    return { success: true, data: row };
  } catch (error) {
    return { success: false, error: error instanceof Error ? error.message : "Jawaban belum tersimpan." };
  }
}

export async function getActiveExamSessionAction(): Promise<SessionActionResult<ExamSessionSnapshot | null>> {
  try {
    const supabase = await getAuthenticatedSupabase();
    const { data, error } = await supabase.rpc("get_active_exam_session");
    if (error) return { success: false, error: "Sesi ujian sebelumnya belum dapat dipulihkan." };
    const row = Array.isArray(data) ? data[0] : data;
    return { success: true, data: row ?? null };
  } catch (error) {
    return { success: false, error: error instanceof Error ? error.message : "Sesi ujian belum dapat dipulihkan." };
  }
}

export async function submitExamSessionAction(sessionId: string): Promise<SessionActionResult<{
  attempt_id: string; total_questions: number; correct_answers: number; score: number; completed_at: string;
}>> {
  try {
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(sessionId)) {
      return { success: false, error: "ID sesi ujian tidak valid." };
    }
    const supabase = await getAuthenticatedSupabase();
    const { data, error } = await supabase.rpc("submit_exam_session", { p_session_id: sessionId });
    if (error) return { success: false, error: "Pengumpulan belum dapat dikonfirmasi. Periksa riwayat akun sebelum mencoba lagi." };
    const row = Array.isArray(data) ? data[0] : data;
    if (!row?.attempt_id) return { success: false, error: "Server belum mengembalikan hasil pengumpulan." };
    return { success: true, data: row };
  } catch (error) {
    return { success: false, error: error instanceof Error ? error.message : "Pengumpulan belum dapat dikonfirmasi." };
  }
}

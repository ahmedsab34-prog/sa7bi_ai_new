
/**
 * Sa7bi AI - Moondream 3.1 vision adapter for Cloudflare Workers AI.
 * Uses the existing env.AI binding.
 */

export const MOONDREAM_VISION_MODEL =
  "@cf/moondream/moondream3.1-9B-A2B";

const MAX_ATTEMPTS = 2;
const RETRY_DELAY_MS = 500;

function createVisionError(code, details = null) {
  const error = new Error(code);
  error.code = code;

  if (details !== null) {
    error.details = details;
  }

  return error;
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function normalizeImageDataUrl(value) {
  if (typeof value !== "string") {
    throw createVisionError("MOONDREAM_IMAGE_MISSING");
  }

  const image = value.trim();

  if (!image) {
    throw createVisionError("MOONDREAM_IMAGE_MISSING");
  }

  if (
    !/^data:image\/[a-zA-Z0-9.+-]+;base64,[A-Za-z0-9+/=\s]+$/.test(
      image
    )
  ) {
    throw createVisionError("MOONDREAM_INVALID_IMAGE_DATA");
  }

  return image;
}

function extractAnswer(result) {
  const candidates = [
    result?.answer,
    result?.response,
    result?.text,
    result?.description,
    result?.result?.answer,
    result?.result?.response,
    result?.result?.text,
  ];

  for (const candidate of candidates) {
    if (
      typeof candidate === "string" &&
      candidate.trim()
    ) {
      return candidate.trim();
    }
  }

  return "";
}

export async function generateMoondreamVision({
  env,
  imageDataUrl,
  question,
} = {}) {
  if (!env?.AI || typeof env.AI.run !== "function") {
    throw createVisionError("WORKERS_AI_BINDING_MISSING");
  }

  // Validate before making any paid/provider request.
  const image = normalizeImageDataUrl(imageDataUrl);

  const cleanQuestion =
    typeof question === "string" && question.trim()
      ? question.trim().slice(0, 12000)
      : "حلل الصورة المرفقة واشرح الأشياء والنصوص الظاهرة بوضوح، ولا تخمن ما لا يظهر.";

  let lastError = null;

  for (let attempt = 1; attempt <= MAX_ATTEMPTS; attempt += 1) {
    let raw;

    try {
      raw = await env.AI.run(MOONDREAM_VISION_MODEL, {
        task: "query",
        image,
        question: cleanQuestion,
      });
    } catch (cause) {
      lastError = createVisionError(
        "MOONDREAM_VISION_REQUEST_FAILED",
        {
          cause: cause?.code || cause?.name || "provider_error",
          attempt,
        }
      );

      if (attempt < MAX_ATTEMPTS) {
        await sleep(RETRY_DELAY_MS);
        continue;
      }

      throw lastError;
    }

    const answer = extractAnswer(raw);

    if (answer) {
      return {
        answer,
        model: MOONDREAM_VISION_MODEL,
        provider: "cloudflare-workers-ai",
        attempts: attempt,
        raw,
      };
    }

    lastError = createVisionError(
      "MOONDREAM_VISION_EMPTY_RESPONSE",
      { attempt }
    );

    if (attempt < MAX_ATTEMPTS) {
      await sleep(RETRY_DELAY_MS);
    }
  }

  throw lastError ||
    createVisionError("MOONDREAM_VISION_EMPTY_RESPONSE");
}

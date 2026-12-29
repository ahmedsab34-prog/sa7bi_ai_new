// backend/src/ai/gemini.js
// Sa7bi AI - Gemini Provider

const DEFAULT_GEMINI_TEXT_MODEL = "gemini-3.8-flash";
const DEFAULT_GEMINI_IMAGE_MODEL = "gemini-3.1-flash-image";

const GEMINI_API_BASE =
  "https://generativelanguage.googleapis.com/v1beta/models";

const DEFAULT_IMAGE_PROMPT =
  "حلل الصور المرفقة بدقة، واقرأ النصوص الواضحة فيها، واشرح الأشياء المهمة الظاهرة فقط دون تخمين.";

const MAX_INPUT_IMAGES = 14;
const MAX_IMAGE_DATA_URL_LENGTH = 8 * 1024 * 1024;
const MAX_OUTPUT_TOKENS = 4096;

const GEMINI_MAX_ATTEMPTS = 2;
const GEMINI_RETRY_DELAY_MS = 700;

const ALLOWED_ASPECT_RATIOS = new Set([
  "1:1", "1:4", "4:1", "1:8", "8:1",
  "2:3", "3:2", "3:4", "4:3",
  "4:5", "5:4", "9:16", "16:9", "21:9",
]);

const ALLOWED_IMAGE_SIZES = new Set([
  "512", "1K", "2K", "4K",
]);

/* -------------------------------------------------------------------------- */
/* Configuration                                                              */
/* -------------------------------------------------------------------------- */

function getGeminiApiKey(env) {
  const key =
    typeof env?.GEMINI_API_KEY === "string"
      ? env.GEMINI_API_KEY.trim()
      : "";

  if (!key) {
    const error = new Error("GEMINI_API_KEY_MISSING");
    error.code = "GEMINI_API_KEY_MISSING";
    throw error;
  }

  return key;
}

function getTextModel(env) {
  const model =
    typeof env?.GEMINI_TEXT_MODEL === "string"
      ? env.GEMINI_TEXT_MODEL.trim()
      : "";

  return model || DEFAULT_GEMINI_TEXT_MODEL;
}

function getImageModel(env) {
  const model =
    typeof env?.GEMINI_IMAGE_MODEL === "string"
      ? env.GEMINI_IMAGE_MODEL.trim()
      : "";

  return model || DEFAULT_GEMINI_IMAGE_MODEL;
}

/* -------------------------------------------------------------------------- */
/* Errors                                                                     */
/* -------------------------------------------------------------------------- */

function getErrorMessage(data, status) {
  return (
    data?.error?.message ||
    data?.message ||
    `Gemini HTTP ${status}`
  );
}

/* -------------------------------------------------------------------------- */
/* Gemini HTTP request                                                        */
/* -------------------------------------------------------------------------- */

async function geminiRequest(env, model, body) {
  const apiKey = getGeminiApiKey(env);

  const url =
    `${GEMINI_API_BASE}/${encodeURIComponent(model)}:generateContent`;

  let response;

  try {
    response = await fetch(url, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": apiKey,
      },
      body: JSON.stringify(body),
    });
  } catch (cause) {
    const error = new Error("GEMINI_NETWORK_ERROR");
    error.code = "GEMINI_NETWORK_ERROR";
    error.cause =
      cause?.message ||
      cause?.name ||
      "network_error";
    throw error;
  }

  let raw;

  try {
    raw = await response.text();
  } catch (cause) {
    const error = new Error("GEMINI_NETWORK_ERROR");
    error.code = "GEMINI_NETWORK_ERROR";
    error.cause =
      cause?.message ||
      cause?.name ||
      "response_read_error";
    throw error;
  }

  let data;

  try {
    data = raw.trim() ? JSON.parse(raw) : {};
  } catch {
    data = { raw };
  }

  if (!response.ok) {
    const error = new Error(
      getErrorMessage(data, response.status)
    );

    error.code = "GEMINI_HTTP_ERROR";
    error.status = response.status;
    error.data = data;

    throw error;
  }

  return data;
}

/* -------------------------------------------------------------------------- */
/* Image validation                                                           */
/* -------------------------------------------------------------------------- */

function normalizeBase64Image(value, declaredMimeType = "") {
  if (typeof value !== "string" || !value.trim()) return null;

  const base64 = value.replace(/\s+/g, "");

  if (
    !base64 ||
    base64.length % 4 === 1 ||
    !/^[A-Za-z0-9+/]*={0,2}$/.test(base64)
  ) {
    return null;
  }

  let bytes;

  try {
    bytes = atob(base64);
  } catch {
    return null;
  }

  if (!bytes || bytes.length < 12) return null;

  const b = (i) => bytes.charCodeAt(i);
  let mimeType = "";

  if (
    b(0) === 0x89 &&
    b(1) === 0x50 &&
    b(2) === 0x4e &&
    b(3) === 0x47 &&
    b(4) === 0x0d &&
    b(5) === 0x0a &&
    b(6) === 0x1a &&
    b(7) === 0x0a
  ) {
    mimeType = "image/png";
  } else if (
    b(0) === 0xff &&
    b(1) === 0xd8 &&
    b(2) === 0xff
  ) {
    mimeType = "image/jpeg";
  } else if (
    bytes.slice(0, 4) === "RIFF" &&
    bytes.slice(8, 12) === "WEBP"
  ) {
    mimeType = "image/webp";
  } else if (
    bytes.slice(0, 6) === "GIF87a" ||
    bytes.slice(0, 6) === "GIF89a"
  ) {
    mimeType = "image/gif";
  } else {
    return null;
  }

  const declared =
    typeof declaredMimeType === "string"
      ? declaredMimeType.trim().toLowerCase()
      : "";

  if (declared && declared !== mimeType) return null;

  return {
    base64,
    mimeType,
  };
}

/* -------------------------------------------------------------------------- */
/* Response extraction                                                        */
/* -------------------------------------------------------------------------- */

function extractGeminiParts(data) {
  const parts = [];

  const candidates =
    Array.isArray(data?.candidates)
      ? data.candidates
      : [];

  for (const candidate of candidates) {
    const candidateParts =
      Array.isArray(candidate?.content?.parts)
        ? candidate.content.parts
        : [];

    for (const part of candidateParts) {
      if (part) parts.push(part);
    }
  }

  return parts;
}

function extractGeminiText(data) {
  const parts = extractGeminiParts(data);
  const texts = [];

  for (const part of parts) {
    if (
      typeof part?.text === "string" &&
      part.text.trim()
    ) {
      texts.push(part.text.trim());
    }
  }

  return texts.join("\n").trim();
}

function extractGeminiImage(data) {
  const parts = extractGeminiParts(data);

  for (const part of parts) {
    const inline =
      part?.inlineData ||
      part?.inline_data;

    if (!inline || typeof inline.data !== "string") {
      continue;
    }

    const normalized = normalizeBase64Image(
      inline.data,
      inline.mimeType || inline.mime_type || ""
    );

    if (normalized) return normalized;
  }

  return null;
}

/* -------------------------------------------------------------------------- */
/* Image input helpers                                                        */
/* -------------------------------------------------------------------------- */

function dataUrlParts(dataUrl) {
  if (
    typeof dataUrl !== "string" ||
    !dataUrl.trim()
  ) {
    return null;
  }

  const image = dataUrl.trim();

  if (image.length > MAX_IMAGE_DATA_URL_LENGTH) {
    const error = new Error("GEMINI_IMAGE_TOO_LARGE");
    error.code = "GEMINI_IMAGE_TOO_LARGE";
    throw error;
  }

  const match = image.match(
    /^data:(image\/[a-z0-9.+-]+);base64,([A-Za-z0-9+/=\s]+)$/i
  );

  if (!match) return null;

  const normalized = normalizeBase64Image(
    match[2],
    match[1]
  );

  if (!normalized) {
    const error = new Error("GEMINI_INVALID_IMAGE_DATA");
    error.code = "GEMINI_INVALID_IMAGE_DATA";
    throw error;
  }

  return {
    mimeType: normalized.mimeType,
    data: normalized.base64,
  };
}

function normalizeImageDataUrls(imageDataUrls) {
  if (!Array.isArray(imageDataUrls)) return [];

  const images = [];

  for (const imageDataUrl of imageDataUrls) {
    if (images.length >= MAX_INPUT_IMAGES) break;

    const parsed = dataUrlParts(imageDataUrl);

    if (parsed) images.push(parsed);
  }

  return images;
}

function buildGeminiParts(text, imageDataUrls = []) {
  const parts = [];

  if (
    typeof text === "string" &&
    text.trim()
  ) {
    parts.push({ text: text.trim() });
  }

  const images =
    normalizeImageDataUrls(imageDataUrls);

  for (const image of images) {
    parts.push({
      inlineData: {
        mimeType: image.mimeType,
        data: image.data,
      },
    });
  }

  return parts;
}

/* -------------------------------------------------------------------------- */
/* Conversation construction                                                  */
/* -------------------------------------------------------------------------- */

function buildContents(
  messages,
  imageDataUrls = [],
  imagePrompt = ""
) {
  const contents = [];

  const normalizedMessages =
    Array.isArray(messages) ? messages : [];

  for (const message of normalizedMessages) {
    if (
      !message ||
      typeof message !== "object"
    ) {
      continue;
    }

    const text =
      typeof message.content === "string"
        ? message.content.trim()
        : "";

    if (!text) continue;

    const role =
      message.role === "assistant"
        ? "model"
        : "user";

    contents.push({
      role,
      parts: [{ text }],
    });
  }

  const images =
    normalizeImageDataUrls(imageDataUrls);

  if (images.length) {
    const parts = buildGeminiParts(
      imagePrompt || DEFAULT_IMAGE_PROMPT,
      imageDataUrls
    );

    if (parts.length) {
      contents.push({
        role: "user",
        parts,
      });
    }
  }

  return contents;
}

function normalizeSystemInstruction(instructions) {
  if (
    typeof instructions !== "string" ||
    !instructions.trim()
  ) {
    return undefined;
  }

  return {
    parts: [{ text: instructions.trim() }],
  };
}

/* -------------------------------------------------------------------------- */
/* Generation configuration                                                  */
/* -------------------------------------------------------------------------- */

function normalizeMaxOutputTokens(value) {
  const parsed = Number(value);

  if (!Number.isFinite(parsed)) return 1200;

  return Math.max(
    64,
    Math.min(
      MAX_OUTPUT_TOKENS,
      Math.floor(parsed)
    )
  );
}

function normalizeAspectRatio(value) {
  const ratio =
    typeof value === "string"
      ? value.trim()
      : "";

  return ALLOWED_ASPECT_RATIOS.has(ratio)
    ? ratio
    : "1:1";
}

function normalizeImageSize(value) {
  const size =
    typeof value === "string"
      ? value.trim()
      : "";

  return ALLOWED_IMAGE_SIZES.has(size)
    ? size
    : "1K";
}

/* -------------------------------------------------------------------------- */
/* Bounded retry helpers                                                      */
/* -------------------------------------------------------------------------- */

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function isRetryableGeminiError(error) {
  const code =
    String(error?.code || "").toUpperCase();

  const status =
    Number(error?.status || 0);

  const message =
    String(error?.message || "").toLowerCase();

  if (
    code.includes("MISSING") ||
    code.includes("EMPTY_CONTENT") ||
    code.includes("EMPTY_IMAGE_PROMPT") ||
    code.includes("TOO_LARGE")
  ) {
    return false;
  }

  return (
    code === "GEMINI_NETWORK_ERROR" ||
    status === 408 ||
    status === 409 ||
    status === 425 ||
    status === 429 ||
    status >= 500 ||
    code === "GEMINI_EMPTY_RESPONSE" ||
    code === "GEMINI_NO_IMAGE_RESULT" ||
    message.includes("timeout") ||
    message.includes("temporarily") ||
    message.includes("connection reset")
  );
}

async function withGeminiRetry(operation) {
  let lastError;

  for (
    let attempt = 1;
    attempt <= GEMINI_MAX_ATTEMPTS;
    attempt += 1
  ) {
    try {
      const result = await operation();

      return {
        ...result,
        attempts: attempt,
      };
    } catch (error) {
      lastError = error;

      if (
        attempt >= GEMINI_MAX_ATTEMPTS ||
        !isRetryableGeminiError(error)
      ) {
        throw error;
      }

      await sleep(GEMINI_RETRY_DELAY_MS);
    }
  }

  throw lastError;
}

/* -------------------------------------------------------------------------- */
/* Text + vision generation                                                   */
/* -------------------------------------------------------------------------- */

async function generateGeminiTextOnce({
  env,
  messages,
  instructions,
  imageDataUrls = [],
  imagePrompt = "",
  maxOutputTokens = 1200,
} = {}) {
  const model = getTextModel(env);

  const contents = buildContents(
    messages,
    imageDataUrls,
    imagePrompt
  );

  if (!contents.length) {
    const error = new Error("GEMINI_EMPTY_CONTENT");
    error.code = "GEMINI_EMPTY_CONTENT";
    throw error;
  }

  const body = {
    contents,
    generationConfig: {
      maxOutputTokens:
        normalizeMaxOutputTokens(maxOutputTokens),
    },
  };

  const systemInstruction =
    normalizeSystemInstruction(instructions);

  if (systemInstruction) {
    body.systemInstruction = systemInstruction;
  }

  const data = await geminiRequest(
    env,
    model,
    body
  );

  const answer = extractGeminiText(data);

  if (!answer) {
    const error = new Error("GEMINI_EMPTY_RESPONSE");
    error.code = "GEMINI_EMPTY_RESPONSE";
    error.data = data;
    throw error;
  }

  return {
    answer,
    model,
    raw: data,
  };
}

/* -------------------------------------------------------------------------- */
/* Image generation / editing                                                 */
/* -------------------------------------------------------------------------- */

async function generateGeminiImageOnce({
  env,
  prompt,
  imageDataUrls = [],
  aspectRatio = "1:1",
  imageSize = "1K",
} = {}) {
  const model = getImageModel(env);

  const normalizedPrompt =
    typeof prompt === "string"
      ? prompt.trim()
      : "";

  if (!normalizedPrompt) {
    const error =
      new Error("GEMINI_EMPTY_IMAGE_PROMPT");

    error.code = "GEMINI_EMPTY_IMAGE_PROMPT";
    throw error;
  }

  const images =
    normalizeImageDataUrls(imageDataUrls);

  const parts = buildGeminiParts(
    normalizedPrompt,
    imageDataUrls
  );

  if (!parts.length) {
    const error =
      new Error("GEMINI_EMPTY_IMAGE_PROMPT");

    error.code = "GEMINI_EMPTY_IMAGE_PROMPT";
    throw error;
  }

  const normalizedRatio =
    normalizeAspectRatio(aspectRatio);

  const normalizedSize =
    normalizeImageSize(imageSize);

  const body = {
    contents: [
      {
        role: "user",
        parts,
      },
    ],

    generationConfig: {
      responseModalities: [
        "TEXT",
        "IMAGE",
      ],

      imageConfig: {
        aspectRatio: normalizedRatio,
        imageSize: normalizedSize,
      },
    },
  };

  const data = await geminiRequest(
    env,
    model,
    body
  );

  const image = extractGeminiImage(data);

  if (!image) {
    const error =
      new Error("GEMINI_NO_IMAGE_RESULT");

    error.code = "GEMINI_NO_IMAGE_RESULT";
    error.data = data;
    error.imageCount = images.length;

    throw error;
  }

  return {
    imageDataUrl:
      \`data:\${image.mimeType};base64,\${image.base64}\`,

    mimeType: image.mimeType,
    model,
    text: extractGeminiText(data),
    imageCount: images.length,
    aspectRatio: normalizedRatio,
    imageSize: normalizedSize,
    raw: data,
  };
}

/* -------------------------------------------------------------------------- */
/* Provider status                                                            */
/* -------------------------------------------------------------------------- */

export function isGeminiConfigured(env) {
  return Boolean(
    typeof env?.GEMINI_API_KEY === "string" &&
    env.GEMINI_API_KEY.trim()
  );
}

export function getGeminiModels(env) {
  return {
    text: getTextModel(env),
    image: getImageModel(env),
  };
}

/* -------------------------------------------------------------------------- */
/* Public bounded-retry entry points                                          */
/* -------------------------------------------------------------------------- */

export async function generateGeminiText(options = {}) {
  return withGeminiRetry(
    () => generateGeminiTextOnce(options)
  );
}

export async function generateGeminiImage(options = {}) {
  return withGeminiRetry(
    () => generateGeminiImageOnce(options)
  );
}

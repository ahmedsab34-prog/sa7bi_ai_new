/**
 * Sa7bi AI - Moondream 3.1 vision adapter for Cloudflare Workers AI.
 * Uses the existing env.AI binding.
 */

export const MOONDREAM_VISION_MODEL =
  "@cf/moondream/moondream3.1-9B-A2B";

const MAX_ATTEMPTS = 2;
const RETRY_DELAY_MS = 500;
const MAX_IMAGE_DATA_URL_LENGTH = 20 * 1024 * 1024;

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

function readUint32BE(bytes, offset) {
  if (offset < 0 || offset + 4 > bytes.length) {
    return null;
  }

  return (
    bytes.charCodeAt(offset) * 0x1000000 +
    bytes.charCodeAt(offset + 1) * 0x10000 +
    bytes.charCodeAt(offset + 2) * 0x100 +
    bytes.charCodeAt(offset + 3)
  );
}

function readUint32LE(bytes, offset) {
  if (offset < 0 || offset + 4 > bytes.length) {
    return null;
  }

  return (
    bytes.charCodeAt(offset) +
    bytes.charCodeAt(offset + 1) * 0x100 +
    bytes.charCodeAt(offset + 2) * 0x10000 +
    bytes.charCodeAt(offset + 3) * 0x1000000
  );
}

function hasValidPngStructure(bytes) {
  if (
    bytes.length < 45 ||
    bytes.slice(0, 8) !== "\x89PNG\r\n\x1a\n"
  ) {
    return false;
  }

  let offset = 8;
  let hasIHDR = false;
  let hasIDAT = false;
  let hasIEND = false;

  while (offset + 12 <= bytes.length) {
    const chunkLength = readUint32BE(bytes, offset);

    if (chunkLength === null) {
      return false;
    }

    const chunkType = bytes.slice(offset + 4, offset + 8);
    const chunkEnd = offset + 12 + chunkLength;

    if (
      chunkEnd > bytes.length ||
      chunkEnd < offset
    ) {
      return false;
    }

    if (!hasIHDR) {
      if (chunkType !== "IHDR" || chunkLength !== 13) {
        return false;
      }

      const width = readUint32BE(bytes, offset + 8);
      const height = readUint32BE(bytes, offset + 12);

      if (!width || !height) {
        return false;
      }

      hasIHDR = true;
    } else if (chunkType === "IHDR") {
      return false;
    }

    if (chunkType === "IDAT") {
      hasIDAT = true;
    }

    if (chunkType === "IEND") {
      if (chunkLength !== 0) {
        return false;
      }

      hasIEND = true;
      offset = chunkEnd;
      break;
    }

    offset = chunkEnd;
  }

  return (
    hasIHDR &&
    hasIDAT &&
    hasIEND &&
    offset === bytes.length
  );
}

function hasValidJpegStructure(bytes) {
  if (
    bytes.length < 12 ||
    bytes.charCodeAt(0) !== 0xff ||
    bytes.charCodeAt(1) !== 0xd8
  ) {
    return false;
  }

  let offset = 2;
  let hasFrame = false;
  let hasScan = false;

  while (offset < bytes.length) {
    if (bytes.charCodeAt(offset) !== 0xff) {
      return false;
    }

    while (
      offset < bytes.length &&
      bytes.charCodeAt(offset) === 0xff
    ) {
      offset += 1;
    }

    if (offset >= bytes.length) {
      return false;
    }

    const marker = bytes.charCodeAt(offset);
    offset += 1;

    if (marker === 0xd9) {
      return (
        hasFrame &&
        hasScan &&
        offset === bytes.length
      );
    }

    if (
      marker === 0xd8 ||
      marker === 0x01 ||
      (marker >= 0xd0 && marker <= 0xd7)
    ) {
      continue;
    }

    if (offset + 2 > bytes.length) {
      return false;
    }

    const segmentLength =
      bytes.charCodeAt(offset) * 256 +
      bytes.charCodeAt(offset + 1);

    if (
      segmentLength < 2 ||
      offset + segmentLength > bytes.length
    ) {
      return false;
    }

    if (
      (marker >= 0xc0 && marker <= 0xc3) ||
      (marker >= 0xc5 && marker <= 0xc7) ||
      (marker >= 0xc9 && marker <= 0xcb) ||
      (marker >= 0xcd && marker <= 0xcf)
    ) {
      if (segmentLength < 8) {
        return false;
      }

      const height =
        bytes.charCodeAt(offset + 3) * 256 +
        bytes.charCodeAt(offset + 4);

      const width =
        bytes.charCodeAt(offset + 5) * 256 +
        bytes.charCodeAt(offset + 6);

      if (!width || !height) {
        return false;
      }

      hasFrame = true;
    }

    if (marker === 0xda) {
      if (!hasFrame) {
        return false;
      }

      hasScan = true;

      const eoi = bytes.lastIndexOf("\xff\xd9");

      return (
        eoi >= offset + segmentLength &&
        eoi === bytes.length - 2
      );
    }

    offset += segmentLength;
  }

  return false;
}

function hasValidWebpStructure(bytes) {
  if (
    bytes.length < 20 ||
    bytes.slice(0, 4) !== "RIFF" ||
    bytes.slice(8, 12) !== "WEBP"
  ) {
    return false;
  }

  const riffSize = readUint32LE(bytes, 4);

  if (
    riffSize === null ||
    riffSize + 8 !== bytes.length
  ) {
    return false;
  }

  let offset = 12;
  let hasImageChunk = false;

  while (offset + 8 <= bytes.length) {
    const chunkType = bytes.slice(offset, offset + 4);
    const chunkSize = readUint32LE(bytes, offset + 4);

    if (chunkSize === null) {
      return false;
    }

    const chunkEnd = offset + 8 + chunkSize;
    const paddedEnd = chunkEnd + (chunkSize % 2);

    if (
      chunkEnd > bytes.length ||
      paddedEnd > bytes.length
    ) {
      return false;
    }

    if (
      chunkType === "VP8 " ||
      chunkType === "VP8L" ||
      chunkType === "VP8X"
    ) {
      if (chunkSize > 0) {
        hasImageChunk = true;
      }
    }

    offset = paddedEnd;
  }

  return hasImageChunk && offset === bytes.length;
}

function hasValidGifStructure(bytes) {
  if (
    bytes.length < 20 ||
    (
      bytes.slice(0, 6) !== "GIF87a" &&
      bytes.slice(0, 6) !== "GIF89a"
    )
  ) {
    return false;
  }

  const width =
    bytes.charCodeAt(6) +
    bytes.charCodeAt(7) * 256;

  const height =
    bytes.charCodeAt(8) +
    bytes.charCodeAt(9) * 256;

  if (!width || !height) {
    return false;
  }

  return bytes.charCodeAt(bytes.length - 1) === 0x3b;
}

function detectImageMime(bytes) {
  if (hasValidPngStructure(bytes)) {
    return "image/png";
  }

  if (hasValidJpegStructure(bytes)) {
    return "image/jpeg";
  }

  if (hasValidWebpStructure(bytes)) {
    return "image/webp";
  }

  if (hasValidGifStructure(bytes)) {
    return "image/gif";
  }

  return null;
}

function normalizeImageDataUrl(value) {
  if (typeof value !== "string") {
    throw createVisionError("MOONDREAM_IMAGE_MISSING");
  }

  const input = value.trim();

  if (!input) {
    throw createVisionError("MOONDREAM_IMAGE_MISSING");
  }

  if (input.length > MAX_IMAGE_DATA_URL_LENGTH) {
    throw createVisionError("MOONDREAM_IMAGE_TOO_LARGE");
  }

  const match = input.match(
    /^data:(image\/[a-z0-9.+-]+);base64,([A-Za-z0-9+/=\s]+)$/i
  );

  if (!match) {
    throw createVisionError("MOONDREAM_INVALID_IMAGE_DATA");
  }

  const declaredMime = match[1].toLowerCase();
  let base64 = match[2].replace(/\s+/g, "");

  if (!base64) {
    throw createVisionError("MOONDREAM_INVALID_IMAGE_DATA");
  }

  const remainder = base64.length % 4;

  if (remainder === 1) {
    throw createVisionError("MOONDREAM_INVALID_IMAGE_DATA");
  }

  if (remainder !== 0) {
    base64 += "=".repeat(4 - remainder);
  }

  if (
    !/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(
      base64
    )
  ) {
    throw createVisionError("MOONDREAM_INVALID_IMAGE_DATA");
  }

  let bytes;

  try {
    bytes = atob(base64);
  } catch {
    throw createVisionError("MOONDREAM_INVALID_IMAGE_DATA");
  }

  if (bytes.length < 20) {
    throw createVisionError("MOONDREAM_INVALID_IMAGE_DATA");
  }

  const detectedMime = detectImageMime(bytes);

  if (!detectedMime || detectedMime !== declaredMime) {
    throw createVisionError(
      "MOONDREAM_INVALID_IMAGE_DATA",
      {
        declaredMime,
        detectedMime,
      }
    );
  }

  return `data:${detectedMime};base64,${base64}`;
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

  // Reject malformed images before calling the provider.
  const image = normalizeImageDataUrl(imageDataUrl);

  const cleanQuestion =
    typeof question === "string" && question.trim()
      ? question.trim().slice(0, 12000)
      : "حلل الصورة المرفقة واشرح الأشياء والنصوص الظاهرة بوضوح، ولا تخمن ما لا يظهر.";

  let lastError = null;

  for (
    let attempt = 1;
    attempt <= MAX_ATTEMPTS;
    attempt += 1
  ) {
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

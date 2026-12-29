import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

import {
  runTextOrVisionWithFallback,
  getAIStatus,
} from "./src/ai/ai-router.js";

import {
  MOONDREAM_VISION_MODEL,
  generateMoondreamVision,
} from "./src/ai/moondream-vision.js";

// ==========================================================
// CONFIGURATION CONSISTENCY
// ==========================================================

const wranglerConfig = readFileSync(
  new URL("./wrangler.toml", import.meta.url),
  "utf8",
);

const configuredVisionModel = wranglerConfig.match(
  /^WORKERS_VISION_MODEL\s*=\s*"([^"]+)"\s*$/m,
);

assert.ok(
  configuredVisionModel,
  "WORKERS_VISION_MODEL must exist in backend/wrangler.toml",
);

assert.equal(
  configuredVisionModel[1],
  MOONDREAM_VISION_MODEL,
  "Wrangler vision model must match the active Moondream adapter.",
);

// ==========================================================
// MULTI-IMAGE VISION
// ==========================================================

const imageOne = "data:image/jpeg;base64,YWJj";
const imageTwo = "data:image/png;base64,ZGVm";

const calls = [];

const env = {
  AI: {
    async run(model, input) {
      calls.push({ model, input });

      assert.equal(model, MOONDREAM_VISION_MODEL);
      assert.equal(input.task, "query");

      assert.ok(
        input.image.startsWith("data:image/"),
      );

      assert.ok(
        input.question.includes("حدد النص الظاهر"),
      );

      return {
        answer: `نتيجة تجريبية للصورة رقم ${calls.length}`,
      };
    },
  },
};

const request = new Request(
  "https://worker.test/v1/chat",
  {
    method: "POST",
    headers: {
      "X-Sa7bi-Force-Fallback": "1",
    },
  },
);

const result = await runTextOrVisionWithFallback({
  request,
  env,

  instructions:
    "التزم بوصف ما يظهر فقط.",

  messages: [
    {
      role: "user",
      content: "حلل الصورة وحدد النص الظاهر فيها.",
    },
  ],

  imageDataUrls: [
    imageOne,
    imageTwo,
  ],

  imagePrompt:
    "لا تكرر هذا الطلب إذا كانت الرسالة موجودة بالفعل.",
});

assert.equal(
  calls.length,
  2,
  "Each image must invoke the vision model once.",
);

assert.equal(calls[0].input.image, imageOne);
assert.equal(calls[1].input.image, imageTwo);

assert.equal(result.provider, "cloudflare-workers-ai");
assert.equal(result.fallback, true);
assert.equal(result.model, MOONDREAM_VISION_MODEL);

assert.equal(result.raw.imageCount, 2);
assert.equal(result.raw.analyzedImages, 2);

assert.match(result.answer, /الصورة 1:/);
assert.match(result.answer, /الصورة 2:/);

const status = getAIStatus(env);

assert.equal(
  status.workersAI.models.vision,
  MOONDREAM_VISION_MODEL,
);

// ==========================================================
// MOONDREAM RETRY AFTER TEMPORARY NETWORK FAILURE
// ==========================================================

let transientCalls = 0;

const transientEnv = {
  AI: {
    async run() {
      transientCalls += 1;

      if (transientCalls === 1) {
        throw new Error("temporary network timeout");
      }

      return {
        answer: "تم تحليل الصورة بعد إعادة المحاولة.",
      };
    },
  },
};

const transientResult =
  await generateMoondreamVision({
    env: transientEnv,
    imageDataUrl: imageOne,
    question: "حلل الصورة.",
  });

assert.equal(
  transientCalls,
  2,
  "Moondream must retry one temporary provider failure.",
);

assert.equal(
  transientResult.attempts,
  2,
);

assert.match(
  transientResult.answer,
  /تم تحليل الصورة/,
);

// ==========================================================
// MOONDREAM RETRY AFTER EMPTY RESPONSE
// ==========================================================

let emptyCalls = 0;

const emptyVisionEnv = {
  AI: {
    async run() {
      emptyCalls += 1;

      if (emptyCalls === 1) {
        return {
          answer: "",
        };
      }

      return {
        answer: "إجابة صحيحة بعد الاستجابة الفارغة.",
      };
    },
  },
};

const emptyRetryResult =
  await generateMoondreamVision({
    env: emptyVisionEnv,
    imageDataUrl: imageTwo,
    question: "اقرأ محتوى الصورة.",
  });

assert.equal(
  emptyCalls,
  2,
  "Moondream must retry once after an empty response.",
);

assert.equal(
  emptyRetryResult.attempts,
  2,
);

assert.match(
  emptyRetryResult.answer,
  /إجابة صحيحة/,
);

// ==========================================================
// MOONDREAM DOES NOT RETRY INVALID INPUT
// ==========================================================

let invalidInputCalls = 0;

const invalidInputEnv = {
  AI: {
    async run() {
      invalidInputCalls += 1;

      return {
        answer: "unexpected",
      };
    },
  },
};

await assert.rejects(
  () => generateMoondreamVision({
    env: invalidInputEnv,
    imageDataUrl: "not-an-image",
    question: "اختبار",
  }),

  (error) => {
    assert.equal(
      error.code,
      "MOONDREAM_INVALID_IMAGE_DATA",
    );

    return true;
  },
);

assert.equal(
  invalidInputCalls,
  0,
  "Invalid input must not call the provider.",
);

// ==========================================================
// TEXT PROVIDER FAILURE
// ==========================================================

const textFailureRequest = new Request(
  "https://worker.test/v1/chat",
  {
    method: "POST",
    headers: {
      "X-Sa7bi-Force-Fallback": "1",
    },
  },
);

const failingTextEnv = {
  AI: {
    async run() {
      throw new Error("mock provider failure");
    },
  },
};

await assert.rejects(
  () => runTextOrVisionWithFallback({
    request: textFailureRequest,
    env: failingTextEnv,

    messages: [
      {
        role: "user",
        content: "رسالة اختبار",
      },
    ],
  }),

  (error) => {
    assert.equal(
      error.code,
      "ALL_AI_PROVIDERS_FAILED",
    );

    assert.equal(
      error.cause?.message,
      "WORKERS_TEXT_REQUEST_FAILED",
    );

    return true;
  },
);

// ==========================================================
// EMPTY FALLBACK ANSWER
// ==========================================================

const emptyTextEnv = {
  AI: {
    async run() {
      return {
        response: "",
      };
    },
  },
};

await assert.rejects(
  () => runTextOrVisionWithFallback({
    request: textFailureRequest,
    env: emptyTextEnv,

    messages: [
      {
        role: "user",
        content: "رسالة اختبار",
      },
    ],
  }),

  (error) => {
    assert.equal(
      error.code,
      "ALL_AI_PROVIDERS_FAILED",
    );

    assert.equal(
      error.cause?.message,
      "WORKERS_TEXT_EMPTY",
    );

    return true;
  },
);

console.log(
  "AI vision + bounded retry routing smoke test passed (mocked env.AI; live provider not called).",
);

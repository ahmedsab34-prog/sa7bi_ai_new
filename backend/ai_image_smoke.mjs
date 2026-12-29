import test from "node:test";
import assert from "node:assert/strict";

import { runImageWithFallback } from "./src/ai/ai-router.js";
import { generateWorkersImage } from "./src/ai/workers-ai.js";

// Complete 1x1 PNG fixture.
const PNG_BASE64 =
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/3ioAAAAASUVORK5CYII=";

const PNG_DATA_URL =
  `data:image/png;base64,${PNG_BASE64}`;

// A truncated PNG: correct signature and IHDR start, but no complete image.
const TRUNCATED_PNG_BASE64 = Buffer.from([
  0x89, 0x50, 0x4e, 0x47,
  0x0d, 0x0a, 0x1a, 0x0a,
  0x00, 0x00, 0x00, 0x0d,
  0x49, 0x48, 0x44, 0x52,
]).toString("base64");

function geminiImageResponse(
  base64 = PNG_BASE64,
  mimeType = "image/png",
) {
  return {
    candidates: [{
      content: {
        parts: [{
          inlineData: {
            mimeType,
            data: base64,
          },
        }],
      },
    }],
  };
}

function mockFetchSequence(responses, calls) {
  return async (url, options = {}) => {
    calls.push({
      url: String(url),
      options,
    });

    const next = responses.shift();

    if (!next) {
      throw new Error(
        "Unexpected extra Gemini request in smoke test.",
      );
    }

    return new Response(
      JSON.stringify(next.body),
      {
        status: next.status ?? 200,
        headers: {
          "Content-Type": "application/json",
        },
      },
    );
  };
}

function makeEnv(aiCalls, geminiApiKey = "smoke-test-key") {
  return {
    GEMINI_API_KEY: geminiApiKey,

    AI: {
      async run(model, input) {
        aiCalls.push({
          model,
          input,
        });

        return {
          image: PNG_BASE64,
        };
      },
    },
  };
}

function forcedFallbackRequest() {
  return new Request(
    "https://worker.test/ai/image",
    {
      headers: {
        "X-Sa7bi-Force-Fallback": "1",
      },
    },
  );
}

test(
  "Gemini valid complete PNG is accepted without FLUX fallback",
  async () => {
    const originalFetch = globalThis.fetch;
    const fetchCalls = [];
    const aiCalls = [];

    try {
      globalThis.fetch = mockFetchSequence([
        {
          body: geminiImageResponse(),
        },
      ], fetchCalls);

      const result = await runImageWithFallback({
        env: makeEnv(aiCalls),
        prompt: "Create a simple test image",
      });

      assert.equal(result.provider, "gemini");
      assert.equal(result.fallback, false);
      assert.equal(result.mimeType, "image/png");
      assert.equal(result.imageDataUrl, PNG_DATA_URL);

      assert.equal(fetchCalls.length, 1);
      assert.equal(aiCalls.length, 0);
    } finally {
      globalThis.fetch = originalFetch;
    }
  },
);

test(
  "truncated Gemini PNG is rejected, retried once, then falls back",
  async () => {
    const originalFetch = globalThis.fetch;
    const fetchCalls = [];
    const aiCalls = [];

    const invalidResponse = {
      body: geminiImageResponse(
        TRUNCATED_PNG_BASE64,
        "image/png",
      ),
    };

    try {
      globalThis.fetch = mockFetchSequence([
        invalidResponse,
        invalidResponse,
      ], fetchCalls);

      const result = await runImageWithFallback({
        env: makeEnv(aiCalls),
        prompt: "Create a test image",
      });

      assert.equal(fetchCalls.length, 2);
      assert.equal(aiCalls.length, 1);

      assert.equal(
        result.provider,
        "cloudflare-workers-ai",
      );

      assert.equal(result.fallback, true);
      assert.equal(result.mimeType, "image/png");
      assert.equal(result.imageDataUrl, PNG_DATA_URL);
    } finally {
      globalThis.fetch = originalFetch;
    }
  },
);

test(
  "invalid Base64 Gemini image is rejected and retried once",
  async () => {
    const originalFetch = globalThis.fetch;
    const fetchCalls = [];
    const aiCalls = [];

    const invalidResponse = {
      body: geminiImageResponse(
        "not-valid-base64",
        "image/png",
      ),
    };

    try {
      globalThis.fetch = mockFetchSequence([
        invalidResponse,
        invalidResponse,
      ], fetchCalls);

      const result = await runImageWithFallback({
        env: makeEnv(aiCalls),
        prompt: "Create a test image",
      });

      assert.equal(fetchCalls.length, 2);
      assert.equal(aiCalls.length, 1);
      assert.equal(result.fallback, true);
      assert.equal(
        result.provider,
        "cloudflare-workers-ai",
      );
    } finally {
      globalThis.fetch = originalFetch;
    }
  },
);

test(
  "mismatched Gemini MIME type is rejected",
  async () => {
    const originalFetch = globalThis.fetch;
    const fetchCalls = [];
    const aiCalls = [];

    try {
      globalThis.fetch = mockFetchSequence([
        {
          body: geminiImageResponse(
            PNG_BASE64,
            "image/jpeg",
          ),
        },
        {
          body: geminiImageResponse(
            PNG_BASE64,
            "image/jpeg",
          ),
        },
      ], fetchCalls);

      const result = await runImageWithFallback({
        env: makeEnv(aiCalls),
        prompt: "Create a test image",
      });

      assert.equal(fetchCalls.length, 2);
      assert.equal(aiCalls.length, 1);
      assert.equal(result.fallback, true);
      assert.equal(
        result.provider,
        "cloudflare-workers-ai",
      );
    } finally {
      globalThis.fetch = originalFetch;
    }
  },
);

test(
  "forced fallback without a reference image calls FLUX directly",
  async () => {
    const originalFetch = globalThis.fetch;
    const fetchCalls = [];
    const aiCalls = [];

    try {
      globalThis.fetch = mockFetchSequence(
        [],
        fetchCalls,
      );

      const result = await runImageWithFallback({
        request: forcedFallbackRequest(),
        env: makeEnv(aiCalls),
        prompt: "Create a fallback test image",
      });

      assert.equal(
        result.provider,
        "cloudflare-workers-ai",
      );

      assert.equal(result.fallback, true);
      assert.equal(aiCalls.length, 1);
      assert.equal(fetchCalls.length, 0);

      assert.equal(
        aiCalls[0].input.prompt,
        "Create a fallback test image",
      );
    } finally {
      globalThis.fetch = originalFetch;
    }
  },
);

test(
  "forced fallback with a reference image is rejected without FLUX",
  async () => {
    const originalFetch = globalThis.fetch;
    const fetchCalls = [];
    const aiCalls = [];

    try {
      globalThis.fetch = mockFetchSequence(
        [],
        fetchCalls,
      );

      await assert.rejects(
        runImageWithFallback({
          request: forcedFallbackRequest(),
          env: makeEnv(aiCalls),
          prompt: "Edit this reference image",
          imageDataUrls: [PNG_DATA_URL],
        }),
        (error) =>
          error?.code ===
          "IMAGE_EDIT_FALLBACK_UNSUPPORTED",
      );

      assert.equal(aiCalls.length, 0);
      assert.equal(fetchCalls.length, 0);
    } finally {
      globalThis.fetch = originalFetch;
    }
  },
);

test(
  "Gemini failure with a reference image never calls FLUX",
  async () => {
    const originalFetch = globalThis.fetch;
    const fetchCalls = [];
    const aiCalls = [];

    try {
      globalThis.fetch = mockFetchSequence([
        {
          status: 400,
          body: {
            error: {
              message: "Invalid test request",
            },
          },
        },
      ], fetchCalls);

      await assert.rejects(
        runImageWithFallback({
          env: makeEnv(aiCalls),
          prompt: "Edit this reference image",
          imageDataUrls: [PNG_DATA_URL],
        }),
        (error) =>
          error?.code === "IMAGE_EDIT_FAILED",
      );

      assert.equal(fetchCalls.length, 1);
      assert.equal(aiCalls.length, 0);
    } finally {
      globalThis.fetch = originalFetch;
    }
  },
);

test(
  "Gemini failure without a reference image falls back to FLUX",
  async () => {
    const originalFetch = globalThis.fetch;
    const fetchCalls = [];
    const aiCalls = [];

    try {
      globalThis.fetch = mockFetchSequence([
        {
          status: 400,
          body: {
            error: {
              message: "Invalid test request",
            },
          },
        },
      ], fetchCalls);

      const result = await runImageWithFallback({
        env: makeEnv(aiCalls),
        prompt: "Create an image using fallback",
      });

      assert.equal(fetchCalls.length, 1);
      assert.equal(aiCalls.length, 1);

      assert.equal(
        result.provider,
        "cloudflare-workers-ai",
      );

      assert.equal(result.fallback, true);
      assert.equal(result.mimeType, "image/png");
    } finally {
      globalThis.fetch = originalFetch;
    }
  },
);

test(
  "FLUX accepts a complete valid PNG on the first attempt",
  async () => {
    const aiCalls = [];

    const result = await generateWorkersImage({
      env: {
        AI: {
          async run(model, input) {
            aiCalls.push({ model, input });
            return { image: PNG_BASE64 };
          },
        },
      },
      prompt: "Create a valid test image",
    });

    assert.equal(aiCalls.length, 1);
    assert.equal(result.attempts, 1);
    assert.equal(result.provider, "cloudflare-workers-ai");
    assert.equal(result.mimeType, "image/png");
    assert.equal(result.imageDataUrl, PNG_DATA_URL);
  },
);

test(
  "FLUX retries one invalid image and accepts a valid second result",
  async () => {
    const aiCalls = [];

    const result = await generateWorkersImage({
      env: {
        AI: {
          async run(model, input) {
            aiCalls.push({ model, input });

            if (aiCalls.length === 1) {
              return { image: "not-valid-base64" };
            }

            return { image: PNG_BASE64 };
          },
        },
      },
      prompt: "Create an image and retry an invalid result",
    });

    assert.equal(aiCalls.length, 2);
    assert.equal(result.attempts, 2);
    assert.equal(result.provider, "cloudflare-workers-ai");
    assert.equal(result.mimeType, "image/png");
    assert.equal(result.imageDataUrl, PNG_DATA_URL);
  },
);

test(
  "FLUX rejects two invalid image results after exactly two attempts",
  async () => {
    const aiCalls = [];

    await assert.rejects(
      () => generateWorkersImage({
        env: {
          AI: {
            async run(model, input) {
              aiCalls.push({ model, input });
              return { image: "not-valid-base64" };
            },
          },
        },
        prompt: "Create an image that returns invalid output",
      }),
      (error) => {
        assert.equal(
          error.code,
          "WORKERS_IMAGE_INVALID_RESPONSE",
        );

        return true;
      },
    );

    assert.equal(
      aiCalls.length,
      2,
      "FLUX must stop after the configured two total attempts.",
    );
  },
);

// backend/src/credits-router.js
// Sa7bi AI - Final Credits Router
//
// FINAL ARCHITECTURE
// ------------------
// credits.js
//   = server-authoritative credit ledger
//   = SQLite Durable Object
//
// credits-router.js
//   = HTTP/request-level credit integration
//
// index.js
//   = main Worker route dispatcher
//
// admob-ssv.js
//   = Google AdMob Server-Side Verification
//   = the ONLY public reward path
//
// IMPORTANT
// ---------
// Rewarded-ad credits are NOT granted from the client
// and are NOT exposed through a normal client reward route.

import {
  CREDIT_COSTS,
  getServerCredits,
  reserveCredits,
  commitCredits,
  releaseCredits,
} from "./credits.js";

/* =========================================================
   CONSTANTS
   ========================================================= */

export const CREDIT_DEVICE_HEADER =
  "X-Sa7bi-Device-Id";

export const CREDIT_REQUEST_HEADER =
  "X-Sa7bi-Request-Id";

/* =========================================================
   DEVICE ID
   ========================================================= */

export function getCreditDeviceId(
  request,
  body = {},
) {
  const headerValue =
    request.headers.get(
      CREDIT_DEVICE_HEADER,
    );

  if (
    typeof headerValue === "string" &&
    headerValue.trim()
  ) {
    return headerValue
      .trim()
      .substring(0, 128);
  }

  const bodyValue =
    body?.deviceId ??
    body?.device_id ??
    "";

  if (
    typeof bodyValue === "string" &&
    bodyValue.trim()
  ) {
    return bodyValue
      .trim()
      .substring(0, 128);
  }

  return "";
}

/* =========================================================
   REQUEST ID
   ========================================================= */

export function getCreditRequestId(
  request,
  body = {},
) {
  const headerValue =
    request.headers.get(
      CREDIT_REQUEST_HEADER,
    );

  if (
    typeof headerValue === "string" &&
    headerValue.trim()
  ) {
    return headerValue
      .trim()
      .substring(0, 128);
  }

  const bodyValue =
    body?.requestId ??
    body?.request_id ??
    "";

  if (
    typeof bodyValue === "string" &&
    bodyValue.trim()
  ) {
    return bodyValue
      .trim()
      .substring(0, 128);
  }

  return crypto.randomUUID();
}

/* =========================================================
   OPERATION NORMALIZATION
   ========================================================= */

export function normalizeCreditOperation(
  value,
) {
  if (
    typeof value !== "string"
  ) {
    return "";
  }

  return value
    .trim()
    .toLowerCase();
}

/* =========================================================
   OPERATION → CREDIT COST
   ========================================================= */

export function getCreditCost(
  operation,
) {
  const normalized =
    normalizeCreditOperation(
      operation,
    );

  return (
    CREDIT_COSTS[
      normalized
    ] ?? null
  );
}

/* =========================================================
   CHAT → CREDIT OPERATION
   ========================================================= */

export function getChatCreditOperation(
  body = {},
  imageDataUrls = [],
) {
  if (
    body?.mediaType === "video" ||
    body?.media_type === "video" ||
    body?.videoAnalysis === true ||
    body?.video_analysis === true
  ) {
    return "video_analysis";
  }

  if (
    Array.isArray(imageDataUrls) &&
    imageDataUrls.length > 0
  ) {
    return "image_analysis";
  }

  return "text";
}

/* =========================================================
   IMAGE → CREDIT OPERATION
   ========================================================= */

export function getImageCreditOperation(
  imageDataUrls = [],
) {
  if (
    Array.isArray(imageDataUrls) &&
    imageDataUrls.length > 0
  ) {
    return "image_edit";
  }

  return "image_generation";
}

/* =========================================================
   CREDIT IDENTITY VALIDATION
   ========================================================= */

export function requireCreditIdentity(
  request,
  body = {},
) {
  const deviceId =
    getCreditDeviceId(
      request,
      body,
    );

  if (!deviceId) {
    return {
      ok: false,
      error: "DEVICE_ID_REQUIRED",
      message:
        "A stable Sa7bi device identifier is required.",
    };
  }

  return {
    ok: true,
    deviceId,
  };
}

/* =========================================================
   GET SERVER BALANCE
   ========================================================= */

export async function handleCreditsBalance(
  request,
  env,
) {
  const identity =
    requireCreditIdentity(
      request,
    );

  if (!identity.ok) {
    return identity;
  }

  const balance =
    await getServerCredits(
      env,
      identity.deviceId,
    );

  return {
    ok: true,
    deviceId:
      identity.deviceId,
    ...balance,
  };
}

/* =========================================================
   RESERVE AI CREDITS
   ========================================================= */

export async function reserveAIRequestCredits(
  request,
  env,
  {
    body = {},
    operation,
    requestId,
  } = {},
) {
  const identity =
    requireCreditIdentity(
      request,
      body,
    );

  if (!identity.ok) {
    return identity;
  }

  const normalizedOperation =
    normalizeCreditOperation(
      operation,
    );

  const cost =
    getCreditCost(
      normalizedOperation,
    );

  if (cost === null) {
    return {
      ok: false,
      error:
        "UNKNOWN_CREDIT_OPERATION",
      operation:
        normalizedOperation,
    };
  }

  const finalRequestId =
    requestId ||
    getCreditRequestId(
      request,
      body,
    );

  const result =
    await reserveCredits(
      env,
      {
        deviceId:
          identity.deviceId,

        operation:
          normalizedOperation,

        requestId:
          finalRequestId,
      },
    );

  const metadata = {
    deviceId:
      identity.deviceId,

    requestId:
      finalRequestId,

    operation:
      normalizedOperation,

    creditCost:
      cost,
  };

  if (
    result?.ok === true &&
    result?.alreadyReserved === true
  ) {
    return {
      ok: false,

      error:
        "REQUEST_ALREADY_FINALIZED",

      message:
        "A request with this ID already has an active reservation. Do not execute it again.",

      ...metadata,
    };
  }

  return {
    ...result,
    ...metadata,
  };
}

/* =========================================================
   COMMIT AI CREDITS
   ========================================================= */

export async function commitAIRequestCredits(
  request,
  env,
  {
    body = {},
    requestId,
  } = {},
) {
  const identity =
    requireCreditIdentity(
      request,
      body,
    );

  if (!identity.ok) {
    return identity;
  }

  const finalRequestId =
    requestId ||
    getCreditRequestId(
      request,
      body,
    );

  const result =
    await commitCredits(
      env,
      {
        deviceId:
          identity.deviceId,

        requestId:
          finalRequestId,
      },
    );

  return {
    ...result,

    deviceId:
      identity.deviceId,

    requestId:
      finalRequestId,
  };
}

/* =========================================================
   RELEASE AI CREDITS
   ========================================================= */

/**
 * Releases a reservation only when the caller explicitly
 * confirms that the provider operation did not start.
 *
 * safeToRetry:
 *   true  = confirmed failure before provider invocation.
 *   false = default; outcome may be unknown.
 *
 * IMPORTANT:
 * A network timeout, connection reset, or lost response
 * after provider invocation must NOT be marked retryable.
 *
 * credits.js must implement the matching safeToRetry
 * parameter and preserve unknown request states.
 */
export async function releaseAIRequestCredits(
  request,
  env,
  {
    body = {},
    requestId,
    safeToRetry = false,
  } = {},
) {
  const identity =
    requireCreditIdentity(
      request,
      body,
    );

  if (!identity.ok) {
    return identity;
  }

  const finalRequestId =
    requestId ||
    getCreditRequestId(
      request,
      body,
    );

  // Only an explicit boolean true is accepted.
  // Missing, null, strings, and other values remain false.
  const confirmedSafeToRetry =
    safeToRetry === true;

  const result =
    await releaseCredits(
      env,
      {
        deviceId:
          identity.deviceId,

        requestId:
          finalRequestId,

        safeToRetry:
          confirmedSafeToRetry,
      },
    );

  return {
    ...result,

    deviceId:
      identity.deviceId,

    requestId:
      finalRequestId,

    safeToRetry:
      confirmedSafeToRetry,
  };
}

/* =========================================================
   BUILD CREDIT CONTEXT
   ========================================================= */

export function buildCreditContext(
  request,
  body = {},
  operation = "",
) {
  const identity =
    requireCreditIdentity(
      request,
      body,
    );

  if (!identity.ok) {
    return identity;
  }

  const normalizedOperation =
    normalizeCreditOperation(
      operation,
    );

  const creditCost =
    getCreditCost(
      normalizedOperation,
    );

  if (
    creditCost === null
  ) {
    return {
      ok: false,
      error:
        "UNKNOWN_CREDIT_OPERATION",
      operation:
        normalizedOperation,
    };
  }

  return {
    ok: true,

    deviceId:
      identity.deviceId,

    requestId:
      getCreditRequestId(
        request,
        body,
      ),

    operation:
      normalizedOperation,

    creditCost,
  };
}

/* =========================================================
   CREDIT ERROR → HTTP STATUS
   ========================================================= */

export function creditErrorStatus(
  result,
) {
  if (!result) {
    return 500;
  }

  switch (
    result.error
  ) {
    case "DEVICE_ID_REQUIRED":
      return 400;

    case "REQUEST_ID_REQUIRED":
      return 400;

    case "UNKNOWN_CREDIT_OPERATION":
      return 400;

    case "REQUEST_ALREADY_FINALIZED":
      return 409;

    case "RESERVATION_NOT_FOUND":
      return 409;

    case "RESERVATION_NOT_ACTIVE":
      return 409;

    case "RESERVATION_EXPIRED":
      return 409;

    case "REQUEST_OUTCOME_UNKNOWN":
      return 409;

    case "RESERVATION_OUTCOME_UNKNOWN":
      return 409;

    case "REQUEST_ALREADY_COMMITTED":
      return 409;

    case "INSUFFICIENT_CREDITS":
      return 402;

    default:
      return 500;
  }
}

/* =========================================================
   SAFE CREDIT SUMMARY
   ========================================================= */

export function getSafeCreditSummary(
  result,
) {
  if (!result) {
    return null;
  }

  const balance =
    result.balance;

  if (!balance) {
    return null;
  }

  return {
    credits:
      Number(
        balance.credits ?? 0,
      ),

    availableCredits:
      Number(
        balance.availableCredits ?? 0,
      ),

    reservedCredits:
      Number(
        balance.reservedCredits ?? 0,
      ),

    rewardedAdsToday:
      Number(
        balance.rewardedAdsToday ?? 0,
      ),

    rewardedAdDailyLimit:
      Number(
        balance.rewardedAdDailyLimit ?? 0,
      ),

    remainingRewardedAds:
      Number(
        balance.remainingRewardedAds ?? 0,
      ),

    rewardedAdCredits:
      Number(
        balance.rewardedAdCredits ?? 0,
      ),
  };
}

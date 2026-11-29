// Sa7bi AI - Shared API Contract
// This version must match the Flutter client and both Workers.

export const API_CONTRACT_VERSION = "1";

export function rejectIncompatibleApiContract(request) {
  const clientVersion = String(
    request?.headers?.get("X-Sa7bi-API-Contract-Version") || "",
  ).trim();

  // Older installed app versions remain compatible.
  if (!clientVersion || clientVersion === API_CONTRACT_VERSION) {
    return null;
  }

  return new Response(
    JSON.stringify({
      ok: false,
      error: "API_CONTRACT_MISMATCH",
      message:
        "The app and Sa7bi AI backend use incompatible API contracts.",
      expectedApiContractVersion: API_CONTRACT_VERSION,
      receivedApiContractVersion: clientVersion,
    }),
    {
      status: 426,
      headers: {
        "Content-Type": "application/json; charset=utf-8",
        "Cache-Control": "no-store",
        "X-Sa7bi-API-Contract-Version": API_CONTRACT_VERSION,
      },
    },
  );
}

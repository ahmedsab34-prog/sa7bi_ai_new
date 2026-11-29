import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

import {
  API_CONTRACT_VERSION,
  rejectIncompatibleApiContract,
} from "./src/api_contract.js";

const appConfig = await readFile(
  new URL("../lib/config/app_config.dart", import.meta.url),
  "utf8",
);

const networkClient = await readFile(
  new URL("../lib/services/sa7bi_network_client.dart", import.meta.url),
  "utf8",
);

const healthSource = await readFile(
  new URL("./src/health.js", import.meta.url),
  "utf8",
);

const indexSource = await readFile(
  new URL("./src/index.js", import.meta.url),
  "utf8",
);

const indexV2Source = await readFile(
  new URL("./src/index-v2.js", import.meta.url),
  "utf8",
);

// 1. Flutter and backend must declare the same contract version.
assert.match(
  appConfig,
  /apiContractVersion\s*=\s*'1'/,
  "Flutter API contract version must be 1.",
);

assert.equal(
  API_CONTRACT_VERSION,
  "1",
  "Backend API contract version must be 1.",
);

// 2. The Flutter network client must send the contract header.
assert.match(
  networkClient,
  /X-Sa7bi-API-Contract-Version/,
  "Flutter network client must send the API contract header.",
);

// 3. Both Worker entry points must enforce the same contract.
assert.match(
  indexSource,
  /rejectIncompatibleApiContract/,
  "Primary backend router must enforce API contract compatibility.",
);

assert.match(
  indexV2Source,
  /rejectIncompatibleApiContract/,
  "Primary Worker entry point must enforce API contract compatibility.",
);

// 4. Health response must expose the contract version.
assert.match(
  healthSource,
  /apiContractVersion/,
  "Health response must expose the API contract version.",
);

// 5. Legacy clients without a contract header remain accepted.
const legacyRequest = new Request("https://example.test/health");

assert.equal(
  rejectIncompatibleApiContract(legacyRequest),
  null,
  "Legacy clients without a contract header must remain accepted.",
);

// 6. Matching clients are accepted.
const matchingRequest = new Request(
  "https://example.test/health",
  {
    headers: {
      "X-Sa7bi-API-Contract-Version": API_CONTRACT_VERSION,
    },
  },
);

assert.equal(
  rejectIncompatibleApiContract(matchingRequest),
  null,
  "Matching API contract versions must be accepted.",
);

// 7. Incompatible clients must receive HTTP 426.
const incompatibleRequest = new Request(
  "https://example.test/health",
  {
    headers: {
      "X-Sa7bi-API-Contract-Version": "999",
    },
  },
);

const mismatchResponse =
  rejectIncompatibleApiContract(incompatibleRequest);

assert.ok(
  mismatchResponse,
  "An incompatible API contract must be rejected.",
);

assert.equal(
  mismatchResponse.status,
  426,
  "An incompatible API contract must return HTTP 426.",
);

assert.equal(
  mismatchResponse.headers.get("X-Sa7bi-API-Contract-Version"),
  API_CONTRACT_VERSION,
  "Mismatch response must identify the backend contract version.",
);

const mismatchBody = await mismatchResponse.json();

assert.equal(mismatchBody.ok, false);
assert.equal(mismatchBody.error, "API_CONTRACT_MISMATCH");
assert.equal(
  mismatchBody.expectedApiContractVersion,
  API_CONTRACT_VERSION,
);
assert.equal(
  mismatchBody.receivedApiContractVersion,
  "999",
);

console.log("PASS: Sa7bi API contract smoke tests.");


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

// 1. Flutter and backend must use the same contract.
assert.match(
  appConfig,
  /apiContractVersion\s*=\s*'1'/,
);

assert.equal(API_CONTRACT_VERSION, "1");

// 2. Flutter must attach the contract header.
assert.match(
  networkClient,
  /request\.headers\[['"]X-Sa7bi-API-Contract-Version['"]\]\s*=\s*AppConfig\.apiContractVersion/,
);

// 3. Both Worker entry points must execute the guard.
for (const [name, source] of [
  ["legacy Primary router", indexSource],
  ["active Primary router", indexV2Source],
]) {
  assert.match(
    source,
    /const\s+contractResponse\s*=\s*rejectIncompatibleApiContract\(request\)/,
    `${name}: contract guard must execute.`,
  );

  assert.match(
    source,
    /if\s*\(contractResponse\)\s*return\s+contractResponse/,
    `${name}: incompatible requests must be rejected.`,
  );
}

// 4. Health must expose contract and source identity.
assert.match(
  healthSource,
  /apiContractVersion:\s*API_CONTRACT_VERSION/,
);

assert.match(
  healthSource,
  /sourceCommit:\s*getSourceCommit\(env\)/,
);

// 5. Legacy clients remain compatible.
const legacyRequest = new Request(
  "https://example.test/health",
);

assert.equal(
  rejectIncompatibleApiContract(legacyRequest),
  null,
);

// 6. Matching clients are accepted.
const matchingRequest = new Request(
  "https://example.test/health",
  {
    headers: {
      "X-Sa7bi-API-Contract-Version":
        API_CONTRACT_VERSION,
    },
  },
);

assert.equal(
  rejectIncompatibleApiContract(matchingRequest),
  null,
);

// 7. Incompatible clients receive HTTP 426.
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

assert.ok(mismatchResponse);

assert.equal(
  mismatchResponse.status,
  426,
);

assert.equal(
  mismatchResponse.headers.get(
    "X-Sa7bi-API-Contract-Version",
  ),
  API_CONTRACT_VERSION,
);

const mismatchBody = await mismatchResponse.json();

assert.equal(mismatchBody.ok, false);
assert.equal(
  mismatchBody.error,
  "API_CONTRACT_MISMATCH",
);

assert.equal(
  mismatchBody.expectedApiContractVersion,
  API_CONTRACT_VERSION,
);

assert.equal(
  mismatchBody.receivedApiContractVersion,
  "999",
);

console.log(
  "PASS: Sa7bi API contract smoke tests.",
);

# Threat model

## What this project does and where untrusted input enters
- Solidara: real-world-asset tokenization. Solidity contracts in `contracts/src/` (Foundry): permissioned ERC-20/721/1155 and
  ERC-4626 tokens (ERC-7943), an ERC-3643 compliance module, fixed-price primary sales, a proof-of-asset oracle (`AssetOracle`)
  that gates every sale, Merkle USDC payouts (`Distributor`), and IP asset/license registries.
- Untrusted: buyers calling the sale contracts, anyone relaying payout claims, verifiers' EIP-712 signatures relayed by anyone,
  licensees, and token holders transferring tokens.
- Trusted but bounded: the platform Safe (approves verifiers, sets check requirements and its own fees), issuers (admins of
  their own tokens and sales), approved verifiers (sign checks of the kinds they are allowed). See contracts/README.md "Trust model".

## Components that matter most / least
- Most: `oracle/AssetOracle.sol`, `sale/*`, `distribution/Distributor.sol`, `compliance/*`, `tokens/*`, `vaults/PermissionedVault.sol`,
  `trex/OfferingRulesModule.sol`.
- Less: `ip/*`, `factory/*`, `stellar/*` — still in scope.
- Out of scope: `contracts/lib/` (vendored, already audited T-REX and OnchainID; OpenZeppelin; forge-std), `src/test-helpers/`,
  the Soroban contracts in `stellar/` at the repo root, and the off-chain `api/` and `web/`.

## How to exercise it
- `cd contracts && forge test --offline` runs 179 tests including fuzz tests (`test/Fuzz.t.sol`).

## How you rate severity
- Critical: an untrusted caller takes sale proceeds, payout funds or tokens; a token reaches an unverified holder; a sale sells
  while the asset is not verified; a payout is claimed twice or by the wrong account.
- High: a verifier, issuer or platform role exceeding its documented bounds (an issuer approving its own asset, the platform
  issuing or revoking licenses, a failed check cleared by a different verifier); compliance rules bypassed on transfer.
- Medium: temporary denial of sales or claims; fee or rounding errors moving value between buyer, issuer and platform.
- Low: dust rounding, gas griefing, event inaccuracies.

## Anything to leave alone
- The platform Safe holding admin roles is a known centralization point; report admin paths only where they break a documented bound.

# Solidara contracts

The on-chain half of Solidara: permissioned tokens, primary sales, the proof-of-asset oracle, holder payouts, the
IP registries and the ERC-3643 platform core. MIT, Solidity 0.8.28, Foundry. The audited ERC-3643 suite (T-REX 4.1.6,
OnchainID 2.2.1) is vendored as pinned GPL-3.0 submodules and compiled with solc 0.8.17.

Mainnet addresses are in the root [README](../README.md#deployed-contracts).

## Build and test

```sh
git submodule update --init --recursive
forge build
forge test                         # 179 tests, incl. fuzz tests (256 runs each by default)
forge test --match-path test/Fuzz.t.sol --fuzz-runs 10000
```

## Audit scope

2,978 non-comment, non-blank lines: everything in `src/` except `test-helpers/TestUSD.sol`, a testnet faucet the
platform refuses to deploy on mainnet.

| Area | File | Lines | What it does |
|---|---|---|---|
| Proof of asset | `oracle/AssetOracle.sol` | 242 | Approved verifiers sign expiring Pass/Fail checks per asset; `isVerified` gates every sale |
| | `oracle/CreAssetFeed.sol` | 61 | Chainlink CRE consumer for per-asset market data |
| | `oracle/cre/ReceiverTemplate.sol`, `IReceiver.sol`, `IERC165.sol` | 149 | Chainlink's CRE receiver base |
| Sales | `sale/PrimarySale.sol` | 118 | Fixed-price ERC-20 sale; proceeds go straight to treasury and platform fee |
| | `sale/PrimarySale1155.sol` | 122 | Same for ERC-1155 items |
| | `sale/PrimarySale721.sol` | 120 | Same for ERC-721 items |
| | `sale/PrimarySale3643.sol` | 119 | Same for ERC-3643 tokens |
| Compliance | `compliance/InvestorRegistry.sol` | 85 | Verified investors, accreditation, country, expiry |
| | `compliance/OfferingRules.sol` | 268 | Holder caps, lockups, resale approval, country rules |
| | `trex/OfferingRulesModule.sol` | 224 | The same rules as an ERC-3643 compliance module |
| | `trex/TREXPlatform.sol` | 59 | Deploys the per-chain ERC-3643 core and issuers' claim issuers |
| Tokens | `tokens/PermissionedToken.sol` | 151 | ERC-20 + ERC-7943 |
| | `tokens/PermissionedMultiToken.sol` | 209 | ERC-1155 + ERC-7943 |
| | `tokens/PermissionedNFT.sol` | 156 | ERC-721 + ERC-7943 |
| | `vaults/PermissionedVault.sol` | 143 | ERC-4626 vault with NAV, deposit cap and proof gating |
| | `factory/TokenizeFactory.sol` | 41 | Deploys per-issuer registries, tokens and vaults |
| | `utils/TokenAdmin.sol` | 11 | Who administers a token (AccessControl or Ownable) |
| Payouts | `distribution/Distributor.sol` | 131 | Merkle payouts in USDC, flat fee on top, sweep after deadline |
| IP | `ip/AssetRegistry.sol` | 114 | One asset NFT per offering: title documents, identifiers, payee |
| | `ip/LicenseRegistry.sol` | 282 | License types, paid licenses as non-transferable NFTs, revenue reports |
| Stellar | `stellar/StellarAssetAnchor.sol` | 22 | EVM identity of a Stellar offering |
| Interfaces | `interfaces/ITREX.sol` | 103 | The T-REX calls the platform makes |
| | `interfaces/IERC7943*.sol` (3 files) | 48 | ERC-7943 fungible, multi-token and NFT interfaces |

**Out of scope:** the vendored T-REX and OnchainID suites (already audited), OpenZeppelin, `test-helpers/TestUSD.sol`,
the Soroban contracts in `../stellar/`, and the off-chain API and web app.

## Trust model

- **Platform** (a Safe multisig per chain) holds `DEFAULT_ADMIN_ROLE` on the oracle, the Distributor, the license
  registry fee and the T-REX core. On the oracle it approves verifiers, sets which checks each asset class needs and
  how long each check may last. It cannot sign checks itself, move issuer funds or change anyone's license.
- **Issuers** deploy their own tokens and sales from their own wallet (normally their treasury multisig) and hold
  every role on them: minting, pausing, forced transfers (`ENFORCER_ROLE`), investor verification. The factory keeps
  no rights over what it deploys.
- **Verifiers** (title companies, appraisers, insurers, custodians) sign checks directly or by EIP-712 signature
  (EOA or ERC-1271), relayed gas-free.
- **Investors** can only receive tokens while the issuer's registry verifies them.

## Properties the tests check

The fuzz suite in `test/Fuzz.t.sol` checks these across random prices, fees, amounts, times and callers:

- A sale charges exactly `quote(tokens)`, rounded up in the issuer's favor by at most one unit, splits it between
  platform fee and treasury, and never holds funds.
- A sale never mints past its cap, and only verified investors can buy.
- A sale gated by the oracle sells only while every required check is current, and stops at the first expiry.
- A verifier can't sign a check that runs past its kind's maximum validity.
- A current Fail can't be overridden by another verifier until it expires; the verifier who issued it can clear it.
- Removing a verifier withdraws every check it signed.
- Each payout leaf is claimed exactly once, always to the holder, whoever relays it; the Distributor never pays out
  more than it was funded.
- After the deadline, a sweep returns exactly the unclaimed amount to the funder, once.
- Only the token's admin can fund a payout, and a fee raised above the funder's `maxFee` is refused.

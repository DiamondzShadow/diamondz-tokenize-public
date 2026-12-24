---
description: "Every contract, workflow, test suite and deployed address, so reviewers can check each claim against code and chain."
cover: .gitbook/assets/cover-technical-paper.jpg
coverY: 0
layout:
  cover:
    visible: true
    size: full
  title:
    visible: true
  description:
    visible: true
  tableOfContents:
    visible: true
  outline:
    visible: true
  pagination:
    visible: true
---

# Technical paper

## Summary

Solidara is a working tokenization platform: platform contracts are deployed on four EVM mainnets and Stellar mainnet, and a complete Canton edition is built and tested. The Canton Foundation approved its validator on December 16, 2026. This paper records what exists, how it fits together and how it is tested, so reviewers can check each claim against code and chain.

| Measure | Count |
| --- | --- |
| EVM mainnets with platform contracts | 4: Arbitrum, Base, Robinhood Chain, XRPL EVM |
| EVM mainnets for token offerings | 5 more: Ethereum, Optimism, Polygon, Avalanche, HyperEVM (ERC-7943, ERC-721, ERC-1155 and ERC-4626 tokens and sales; no ERC-3643 suite, oracle or Distributor yet) |
| EVM testnets with platform contracts | 6: Base Sepolia, Arbitrum Sepolia, Robinhood Chain Testnet, Arc Testnet, Avalanche Fuji, XRPL EVM Testnet |
| Stellar | Mainnet (13 contract codes uploaded) and testnet |
| Canton | CIP-56 token package, registry service and issuer actions; validator approved, node setup next |
| Solidity contracts | 20 in 11 modules, plus Chainlink's CRE receiver template |
| Solidity tests (Foundry, including fuzz tests) | 179 |
| Soroban contract tests | 137 |
| Daml Script tests | 9 |
| End-to-end test scripts | 38 |
| Chainlink CRE workflows deployed | 2 for Solidara (asset feeds, Stellar feeds), on the Chainlink private registry |

The live application runs at [solidara.live](https://solidara.live), with its status at [status.solidara.live](https://status.solidara.live). A public snapshot of the source code (contracts, API, web app and CRE workflows, without keys) is at [github.com/DiamondzShadow/diamondz-tokenize-public](https://github.com/DiamondzShadow/diamondz-tokenize-public).

## Architecture

Issuers and investors act from their own wallets; the platform prepares transactions, and Chainlink supplies independent data.

1. **People.** Issuers, investors, verifiers and white-label brands use the app and sign transactions in their own wallets.
2. **Solidara web app and API.** Issuer wizard, console, marketplace and Contract Builder at solidara.live, one codebase for every brand. The API runs deployment relayers, Didit identity checks, OFAC sanctions screening, Stripe Connect card payments and the Canton registry service. Scheduled jobs on Temporal refresh proof status, gate sales and collect security evidence.
3. **Networks.** EVM mainnets (Arbitrum, Base, Robinhood Chain, XRPL EVM) hold ERC-7943 tokens, ERC-3643 suites, sale and payout contracts, the AssetOracle and CreAssetFeed, and the IP registries. Stellar mainnet holds the OpenZeppelin RWA stack with identity, compliance and a USDC sale contract. Canton holds the CIP-56 token in Daml, with rules and credentials; its validator is approved and node setup is next.
4. **Chainlink CRE.** Every 30 minutes a decentralized oracle network reads Chainlink Data Feeds, market sources and the Stellar ledger, and writes signed marks and attestations to the EVM oracle.

The API never holds issuer funds. Relayer keys pay gas for platform setup steps only, and every offering's admin rights sit with the issuer's wallet or a Safe multisig.

## EVM contracts

Twenty Solidity contracts cover tokens, eligibility, sales, payouts, proof and IP; each offering's contracts are owned by the issuer's wallet or treasury multisig, and the factory keeps no rights over what it deploys.

| Module | Contract | What it enforces |
| --- | --- | --- |
| Tokens | PermissionedToken | ERC-20 + ERC-7943 (uRWA). Only verified wallets send or receive; issuer roles to mint, freeze, force-transfer and pause. |
| Tokens | PermissionedMultiToken | ERC-1155 + ERC-7943 multi-token. Per-item supply cap fixed at creation; freeze and forced transfer per item; holder-initiated retirement for carbon credits. |
| Tokens | PermissionedNFT | ERC-721 + ERC-7943 non-fungible. Ids issued in order and never reused; freeze per token. |
| Vaults | PermissionedVault | ERC-4626 shares for funds and credit or royalty pools; NAV reporter, deposit cap, deposits open only while the asset is verified. |
| Compliance | InvestorRegistry | One per brand: verified wallets, country, accreditation and expiry. Where a Chainalysis sanctions oracle is set, it overrides every entry. |
| Compliance | OfferingRules | Per-offering rules on every mint, transfer and burn: accredited-only, country allow or block list, lockup, maximum balance, maximum holders. |
| ERC-3643 | TREXPlatform, OfferingRulesModule | Platform factory for T-REX suites (token, identity registry, compliance) and a compliance module carrying the same per-offering rules. |
| Sales | PrimarySale, PrimarySale1155, PrimarySale721, PrimarySale3643 | Fixed-price primary sales in stablecoins. Proceeds go straight to the issuer's treasury; the sale never holds funds and sells only while the AssetOracle reports the asset verified. |
| Payouts | Distributor | One per network. Holder balances are snapshotted at a block into a Merkle tree; the offering's admin funds the payout; anyone may submit a claim, and funds always go to the holder. |
| Proof | AssetOracle | Per-class check requirements, platform-approved verifiers, EIP-712 signed attestations with expiry; `isVerified` drives every sale. |
| Proof | CreAssetFeed | Chainlink CRE receiver: batched MARK (market values) and ATTEST (oracle checks) items, accepted only through Chainlink's KeystoneForwarder, with an optional lock to one workflow author. |
| Stellar | StellarAssetAnchor | EVM identity for one Soroban offering, so it can be registered in the AssetOracle and receive CRE marks. |
| IP | AssetRegistry | One asset NFT per offering: metadata, chain-of-title document fingerprint, industry identifiers (EIDR, ISRC, ISWC, parcel numbers), payee and holders' share of license revenue. |
| IP | LicenseRegistry | License types bound to counsel templates by sha256; soulbound license NFTs; negotiated offers; revenue reporting; revocation and expiry. |
| Factory | TokenizeFactory | Deploys per-brand registries and per-asset tokens and vaults, owned by the admin passed in. |
| Utils | TokenAdmin | Resolves who administers any token style the platform deploys. |

## Proof of asset and Chainlink CRE

A token sells only while every check its asset class requires has a current, passing attestation; Chainlink CRE keeps the market side of that record fresh.

**Attestations.** The AssetOracle stores, per asset class, the list of required check kinds: title, mineral title, IP ownership, cap table, registry, valuation, reserves, production, financials, NAV, authenticity and insurance. Platform-approved verifiers sign each check with EIP-712, including a valid-until time. Issuers request checks but never add verifiers. `isVerified(token)` turns false when any required check fails, expires or loses its verifier, and every sale contract reads it before selling.

**CRE workflows.** Two workflows run on Chainlink's private registry under workflow owner `0x99c516870b1532d6A0d8a078653755d5C6e48362`, every 30 minutes.

| Workflow | Reads | Writes |
| --- | --- | --- |
| asset-feeds | Chainlink Data Feeds (WTI, S&P 500, gold, silver, PCE), FRED house price indexes, NY Fed SOFR, equity closes, Story royalty vaults, carbon token balances | MARK items for the eight classes with a market source (all but film and TV, sports and cause shares); REGISTRY attestation for carbon |
| stellar-feeds | The platform's list of Stellar offerings, each anchor in one Multicall3 read, and each Soroban token in one batched Stellar RPC call through Alchemy | MARK supply, cap and paused state; REGISTRY attestation only while the supply-limit module is wired into the token and supply is within it |

Both workflows fail closed: an offering whose anchor does not match, or whose reads fail, gets no item that run, never a false pass. A missing reading from an outside source skips only the value it feeds. Reports arrive only through Chainlink's KeystoneForwarder. Today both workflows target the staging receiver on Base Sepolia (`0x3F4396417f142fD406215E8437C448Cb28bf7552`), where asset-feeds tracks two demo listings, one energy and one real estate; stellar-feeds starts writing once a Stellar offering is listed. The author lock (`setExpectedAuthor`) is not yet set on the staging receiver; setting it is a go-live gate for every production receiver.

## Stellar edition

Stellar offerings run on 13 Soroban contracts built on OpenZeppelin Stellar Contracts v0.8.0 (RWA, the Soroban form of ERC-3643); all 13 codes are uploaded to Stellar mainnet and covered by 137 contract tests.

- **Deployment.** A relayer runs a resumable deployment of each offering's suite. The issuer's account is the token admin from the first step, and admin-only actions such as pause are prepared by the API and signed by the issuer in Freighter.
- **Identity check.** An investor proves control of a Stellar account by signing a message in Freighter (SEP-53), then takes the Didit check. On mainnet the API refuses every step of verifying an account whose check with that issuer hasn't passed.
- **Identity claims.** The claim issuer verifies issuer signatures in Ethereum `personal_sign` format, so issuers sign investor credentials with the same hardware wallet they use on EVM chains.
- **Sales.** A sale contract sells for USDC (Stellar Asset Contract), opens only after the issuer grants it the mint role, and checks the offering's AssetOracle status through its EVM anchor.
- **Proof.** Chainlink CRE reads each offering's supply, cap and paused state from Stellar and records them on the EVM oracle.

| Contract | Mainnet code hash (SHA-256 of the Wasm) |
| --- | --- |
| Token | `5d2dd2b7fc73e7661532f04f3367f033affd181dd59cd66311487fc88fb756ba` |
| Identity registry | `a281391fcfbbe95e5de702d45b19095a6b42c6c00e585431214c7c140efa96e1` |
| Identity | `bdabdd228716a19cc2dfd0bda283c39f0979b0bf9041d28c6a86baf4e2baf768` |
| Identity verifier | `6ea2a404f77e4f3e34daca0ea7ed56dd2bc29127aecf2786455128876b63d769` |
| Claim issuer | `bcbe2d4933620a47735e0a380d449b40473dd6efa82a6ca24749fd24964ad545` |
| Claim topics and issuers | `2cbbc311bddbba637f5d48f2dbf5d09a74af120a69b656dc864b68faffad849b` |
| Compliance | `a7f6972ca3c938fb9dcab970a65bf9b983173fb36cdb8e218f6052d98336071f` |
| Supply limit module | `b0ed4bd7dd69bafeba985c249fd34cb6b6d78d68901c216aef26cfec64044c1d` |
| Maximum balance module | `e2fdfbf460fd5b4c2dd6df3053f28c0fe5c548fb46888f886e54e341fc282fa3` |
| Country allow module | `17e744be528b3f0e50334886238debadd5fb30ea576de2affcbe88a41307f2d8` |
| Country restrict module | `53810896aafeb25baec610f786393be8b4d3257e1bf7efd3c810a89b1f1833f0` |
| Initial lockup module | `6d39b026eab4956901afd61d6bc90b2f4b8b24957297343eda512cb22cd1fe27` |
| Sale | `30035311aa17c162662d551569aec12958f129cfa337482667a921ab117fe815` |

## Canton edition

The Canton edition is complete in code and tested against a local Canton sandbox; the Canton Foundation approved its validator on December 16, 2026, and it goes live on Canton once the node is running.

**Token package (Daml, SDK 3.4.11).** The token implements the Canton token standard (CIP-56) interfaces at a pinned Splice release, so standard Canton wallets can hold and transfer it. Eligibility is enforced on every mint, transfer and settlement.

| Module | Templates | Role |
| --- | --- | --- |
| Registry | InstrumentConfig, TokenTransferPreapproval | Per-instrument factory for mint, burn, transfer and allocation; standing transfer pre-approvals |
| Compliance | InstrumentRules, InvestorCredential, SupplyLedger | Pause, lockup, allowed countries and supply cap; verified-investor credentials with freeze and expiry; supply accounting |
| Token, Locked, Instruction, Allocation | Holdings, escrow, two-step transfers, delivery-versus-payment allocations | Adapted from BootNode's canton-token-forge (MIT) |

**Daml Script tests (9).** A verified transfer settles; an unverified party is refused; a frozen sender is refused; a freeze between offer and acceptance stops settlement; pause stops transfers; lockup holds investors; the country allow list is enforced; the supply cap is enforced; an expired credential is refused.

**Registry service.** Wallets ask a registry which contract to exercise and what to disclose. Solidara's API serves the CIP-56 metadata, transfer-instruction and allocation endpoints under `/api/canton/:network/:admin/registry/`, returning the factory, the instrument's rules and each party's credential.

**Issuer and investor flows.** Issuer actions (deploy, verify investor, issue, freeze, pause, status) run through the API with one admin party per offering. Issuance mints to the treasury and delivers by standard transfer, which the investor accepts in a CIP-103 wallet. Investors can request verification from the offering page. The issuer console, deploy panel and investor screens are built and approved.

**Tests against a sandbox.** Three end-to-end suites run against a local Canton sandbox: registry service (22 checks), issuer actions (26 checks) and the full web flow (55 checks). The investor wallet step has been tested with a stand-in wallet; a test with a production Canton wallet follows network access.

**Scope today.** Issuer controls on Canton are freeze and pause. Token recovery and per-investor balance caps are next on the Canton roadmap.

**Validator plan.** The Canton Foundation approved the validator on December 16, 2026, with Shadow Diamondz Game + Movie Development, Inc. as the approved operator. The validator will run on a dedicated host sized to the Canton documentation's production profile (2 vCPU and 8 GB for validator and participant, with a separate database), with its own static egress address for allow-listing. DevNet comes first, then MainNet.

## Platform services

One TypeScript API and one web app serve every brand; the API prepares and relays, while value-moving transactions are signed by issuers and investors.

- **Workspaces and brands.** Each brand is a workspace with its own team, roles, investor registry, theme, asset menu, fees and custom domain. Custom domains sync into the web server automatically with their own certificates.
- **Identity.** Investors take an ID, selfie and watchlist check on Didit's hosted page (Stripe Identity remains as a fallback provider). Results arrive by signed webhook and are re-read from Didit before they count. On main networks the API requires a passed check before it approves a wallet for an ERC-3643 or Stellar offering, and it refuses if no identity provider is configured. For the other standards the issuer writes to its own InvestorRegistry, and the platform compares every approved wallet with the issuer's checks and shows the counts on the listing. The issuer signs each investor's credential (wallet, country, expiry) with its own wallet; the platform files it on chain after the wallet passes sanctions screening.
- **Go-live clearance.** A main-network offering needs a company verified through Stripe, a signed letter and sign-off from the issuer's securities lawyer bound to a hash of the terms, Solidara's review, a verified officer or a manager that officer named, and a treasury multisig holding admin control.
- **Payments.** Primary sales settle on chain in stablecoins straight to the issuer's treasury. Card payments for IP licenses run on the issuer's own Stripe Connect account as direct charges.
- **Relayers.** Testnet and setup relayers pay gas for platform setup steps (identity contracts, Stellar suite steps). Mainnet offering admin rights pass to the issuer at handover.
- **Scheduled jobs.** Temporal schedules refresh proof-of-asset state for sales every 10 minutes and collect security evidence on a schedule.
- **Contract Builder.** A public page at /builder turns an offering route (506(c), Regulation S, Regulation Crowdfunding through a partner portal), token type, network and rules into plain English and code side by side, then pre-fills the issuer wizard.

## Testing and verification

Every layer has its own automated tests, and mainnet deployments were rehearsed on forks of the target chains before going live.

| Layer | Tooling | Tests |
| --- | --- | --- |
| Solidity contracts | Foundry | 179 tests in 13 suites: tokens, multi-token, NFT, offering rules, sanctions, sales, oracle, CRE feed, Stellar anchor, ERC-3643, ERC-3643 rules, IP registries and fuzz tests |
| Soroban contracts | Rust, soroban-sdk | 137 tests across the 13 contracts |
| Daml | Daml Script | 9 compliance tests |
| Chainlink CRE | CRE simulator | Both workflows simulate against live sources before each deploy |
| Whole platform | 38 end-to-end scripts | Token standards (ERC-1155, ERC-721, ERC-3643), proof of asset, CRE feed, payouts, IP, Stellar testnet and mainnet rules, Canton, KYC (Didit and Stripe Identity), legal sign-off, issuing authority, white-label, workspaces, team roles and invites, the console in a real browser, MFA, billing, content security policy, evidence collection |

Mainnet deployments on Arbitrum, Base and Robinhood Chain were first run on forks of each chain at live gas prices. The IP registries on Base mainnet are verified on Sourcify.

## Security model and operations

Issuers hold their offerings, Safe multisigs hold the platform contracts, and the deployer key holds no admin role on any platform contract.

- **Platform admin.** Platform contracts are administered by Safe multisigs. Checked on chain on 2026-12-24: the AssetOracle's admin is Safe `0x18b2b2ce7d05Bfe0883Ff874ba0C536A89D07363` on Arbitrum, Safe `0xf0e09Bc074e36086f40787F8A02F1895F429342A` on Base, Safe `0x6A9edB61177cD3fEc4D7Ff4FA096527C6f168f35` on Robinhood Chain and Safe `0xD77eDaa55D5Bd112eb30e40E3ED4c5EfF7E5BF99` on XRPL EVM, and the deployer `0xC5D133296E17BA25DF0409a6C31607bf3B78e3e3` holds the admin role on none of them. All four Safes need 2 of 3 signatures, with a hardware wallet among the owners.
- **Offering admin.** Each offering's token, sale and payout funding are controlled by the issuer's wallet or treasury multisig. ERC-3643 upgrades default to issuer-owned implementation authority.
- **Sanctions.** Every wallet is screened against OFAC's sanctioned-address list before a credential is filed, on every network, and screening fails closed if the list can't be read. Where Chainalysis' oracle exists (Arbitrum, Base, Ethereum, Optimism, Polygon, Avalanche), investor registries also consult it on chain; ERC-3643 identity registries have no oracle hook, so the API screen covers them.
- **Oracle trust.** Verifiers are approved by the platform admin, sign with EIP-712 and expire; CRE reports are accepted only via Chainlink's forwarder, and each production receiver is also locked to Solidara's workflow owner before go-live.
- **Operator access.** Operators sign in with thirdweb (Google, Apple, email code or passkey); the server verifies the account's signature, owner and admin roles require two-step verification, and operator rights come from platform-workspace membership. There are no shared admin passwords or API admin keys.
- **Team invites.** Joining a workspace needs a 6-digit code emailed to the invited address. A code is bound to the account that asked for it, lasts 10 minutes and allows 5 tries.
- **Infrastructure.** Host firewall with deny-by-default inbound rules, SSH limited to identity-aware proxy ranges, content security policy, uptime monitoring with a public status page, security logs retained 90 days, the console audit log and evidence exports retained 7 years off-site, a scheduled evidence job, and a rebuild-from-scratch rehearsal completed on a throwaway host.
- **Open items before regulated launch.** Independent smart-contract audit, legal sign-off per offering, and production CRE receivers locked to Solidara's workflow owner.

## Testnet pilots

Two pilots extend payouts beyond the main platform. Both run on test networks with public source code.

| Pilot | What it shows | Where |
| --- | --- | --- |
| Solidara Payouts on Stellar | A compliance module that tracks each holder's share as tokens move; verified holders claim with a passkey | Contract `CDTTMOPXZHPR2CSQSEVMYZGPLM5B5J6SDCFL6C4QHM5JBID3U5ONLB4C`; demo at [payouts.solidara.live](https://payouts.solidara.live); [source](https://github.com/Solidara-Tokenization-Inc/solidara-stellar-payouts) |
| Solidara Payouts on Arc | The same payout design in Solidity, paying in Circle's USDC | Contract `0x545aD19D3fE4D2c83D70367bFAbcBB9b78297670` on Arc Testnet; [source](https://github.com/Solidara-Tokenization-Inc/solidara-arc-payouts) |

## Deployed mainnet addresses

Every address below is live on mainnet and can be checked on the network's explorer; testnet addresses are in the repository's network list.

**Per-network contracts**

| Network | Contract | Address |
| --- | --- | --- |
| Arbitrum | AssetOracle | `0xDf653b2c669A49e725a5A3CE5b75ad026De154A1` |
| Arbitrum | Distributor | `0x2CE49A57d5d69107A5DA5f350F81Cee4369daa0C` |
| Arbitrum | IP AssetRegistry | `0x7e6D5983bF4daFF658bEf2d5fAB2A082976641c4` |
| Arbitrum | IP LicenseRegistry | `0x47c8c67C24bEeCF705aec4273B59f313310E7a74` |
| Base | AssetOracle | `0x322209c05FAeb273864318d40b9B9127C1a23258` |
| Base | Distributor | `0x6A09a1c8d7856977041CC6e220802cF78AF66183` |
| Base | IP AssetRegistry | `0x00fAdc0C46D0877096F956745FE75A0D491767a7` |
| Base | IP LicenseRegistry | `0xfB39C3CdDD48b8Ef537115CDC19e266240fc7636` |
| Robinhood Chain | AssetOracle | `0x3677c9Dfa227Ea0338A744f6eb8b0ed155334bf2` |
| Robinhood Chain | Distributor | `0x5190466F8E866E2118FDc5713abF29b2628a967d` |
| XRPL EVM | AssetOracle | `0xe3F850FEa1cA73442EA618AaD0dc2cfc5d35fe21` |
| XRPL EVM | Distributor | `0x6F5ae6a21197eBbC58D02C1208ceAEE2Ee6124Fd` |

**ERC-3643 platform (same address on Arbitrum, Base, Robinhood Chain and XRPL EVM)**

| Contract | Address |
| --- | --- |
| T-REX factory | `0x116eED74469ABf1E4d441f4A2AAbF01ca7DE1899` |
| Implementation authority | `0xA06b42451600F2CA10D21665f2A931df058b6d4d` |
| Implementation authority factory | `0xb79CeA785C59080090b4d9C09E6c8ccab6B6037D` |
| Identity factory | `0x4d0347e8F8ec803cf7A48c69200C230F7F82594c` |
| Offering rules module (Arbitrum, Base, Robinhood Chain) | `0x3cF15D0Ae4CD0190428c918bde975Da79525E1fC` |
| Offering rules module (XRPL EVM) | `0x6410ef5B7A142fedd9b094B3Cd58B09589D5e9b3` |

**Chainlink CRE**

| Item | Value |
| --- | --- |
| Workflow owner | `0x99c516870b1532d6A0d8a078653755d5C6e48362` |
| Staging receiver (Base Sepolia CreAssetFeed) | `0x3F4396417f142fD406215E8437C448Cb28bf7552` |

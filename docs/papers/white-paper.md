---
description: "What Solidara does, how proof of asset and compliance work, the networks it runs on, its business model and roadmap."
cover: .gitbook/assets/cover-white-paper.jpg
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

# White paper

## Abstract

Solidara is a platform for issuing, proving and paying out tokenized real-world assets. An issuer turns a building, an oil royalty, a fund, a song catalog or a carbon holding into a compliant on-chain security in one guided flow. Independent verifiers then attest to the asset, Chainlink brings outside data on chain, and holders receive payouts in stablecoins.

One codebase serves eleven asset classes on three kinds of network: EVM chains (Arbitrum, Base, Robinhood Chain and XRPL EVM, plus token offerings on Ethereum, Optimism, Polygon, Avalanche and HyperEVM), Stellar and Canton. Every partner can run Solidara under its own brand and domain. The platform is live at [solidara.live](https://solidara.live), with mainnet contracts on Arbitrum, Base, Robinhood Chain and XRPL EVM and a full Stellar edition. The Canton edition is built and tested, and the Canton Foundation approved its validator on December 16, 2026; setting up the node is next.

## The problem

Owning a share of a real asset is slow, local and hard to check. A minority stake in a building or a royalty stream lives in paper records, settles in weeks and pays out through manual bank runs. Buyers take the issuer's word for what backs the asset.

Tokenization fixes the plumbing but brings three new gaps:

- **Proof.** A token says nothing about the asset behind it. Buyers need evidence they can verify on chain, refreshed as the asset changes.
- **Compliance.** A security token must check who may hold it, in which country and up to what limit, on every transfer.
- **Reach.** Assets, investors and stablecoins sit on different networks. An issuer should choose the network that suits the asset and its investors.

## What Solidara does

Solidara covers an offering's whole life, from first draft to the last payout, in five steps.

{% stepper %}
{% step %}
### Issue

A guided wizard picks the asset class, token standard, network and investor rules, then deploys the contracts from the issuer's own wallet. The public Contract Builder shows the same rules in plain English beside the code.
{% endstep %}

{% step %}
### Prove

Independent verifiers sign the checks each asset class requires (title, valuation, insurance and more). Chainlink workflows publish market data and registry readings on chain.
{% endstep %}

{% step %}
### Sell

A primary sale contract accepts stablecoins and opens only while the asset's proof is current. A failed or expired check pauses new sales automatically.
{% endstep %}

{% step %}
### Pay

The issuer funds a payout in one transaction; every holder claims a pro-rata share based on an on-chain snapshot.
{% endstep %}

{% step %}
### License

Intellectual property such as music and film gets an asset registry and soulbound licenses, with license fees reported on chain.
{% endstep %}
{% endstepper %}

## Asset classes and token standards

Solidara supports eleven asset classes, each with the token standards suited to it (the first listed is the one the wizard recommends) and, where a market source exists, live data published on chain.

| Asset class | Token standards | Data published on chain |
| --- | --- | --- |
| Real estate | ERC-7943, ERC-3643, ERC-4626, ERC-721, ERC-1155 | Appraisal carried forward by a house price index, PCE inflation, REIT index |
| Energy and commodities | ERC-7943, ERC-3643, ERC-4626 | WTI crude price, estimated monthly royalty |
| Private equity and SPVs | ERC-7943, ERC-3643 | S&P 500 benchmark, public comparables |
| Private credit | ERC-7943, ERC-3643, ERC-4626 | SOFR, floating rate (SOFR + spread) |
| Funds and yield vaults | ERC-4626 vault | Net asset value per share from the fund administrator |
| Music and IP royalties | ERC-7943, ERC-3643, with the IP registry | Royalty vault balance |
| Film and TV | ERC-7943, ERC-3643, with the IP registry | License fees reported in the license registry |
| Sports: teams and athletes | ERC-7943, ERC-3643 | Payouts recorded by the Distributor |
| Collectibles and art | ERC-1155, ERC-721 | Gold and silver prices, metal holding value |
| Carbon and impact | ERC-1155 | Credits held, registry attestation |
| Cause royalty shares | ERC-7943, ERC-3643 | Payouts recorded by the Distributor |

A cause royalty share pays verified backers a share of a charitable cause's income until they have received a set multiple of what they put in; after that, every dollar goes to the cause.

ERC-7943 is the universal real-world-asset interface: one permissioned token for fungible units, unique items or multi-item editions. ERC-3643 (T-REX) adds on-chain identity and modular compliance for regulated offerings. On Stellar, offerings use the OpenZeppelin RWA stack, the Soroban form of ERC-3643; on Canton, the CIP-56 token standard.

## Proof of asset

Every offering carries a live, on-chain record of what backs it, and sales stop the moment that record lapses.

1. **Checklist.** Each asset class has a minimum set of checks, such as title, valuation, reserves, insurance or net asset value, set in the AssetOracle contract on each network.
2. **Outside verifiers.** Appraisers, title companies, auditors and insurers sign the checks. Solidara vets and approves verifiers; issuers request checks from them but never appoint them.
3. **Expiry.** Each check carries a valid-until date. A failed or expired check marks the offering unverified, and its sale contract refuses new purchases until a fresh check passes.
4. **Market data.** Chainlink Runtime Environment (CRE) workflows run every 30 minutes on a decentralized oracle network. They read Chainlink Data Feeds, public market sources and the Stellar ledger, then write signed marks and attestations to the oracle. The receiving contract accepts reports only through Chainlink's forwarder contract and only from Solidara's own workflow owner. The workflows run in staging on Base Sepolia today; production receivers follow the go-live gates.

Buyers see the result as a Verified, Paused or Failed badge on every listing, each linked to the signed evidence.

## Compliance and investor eligibility

Eligibility rules live in the token itself, so every transfer is checked on chain, on every network.

- **Identity.** Investors photograph their ID and take a selfie on the secure page of Didit, Solidara's identity provider, which also checks them against sanctions lists and watchlists. Didit keeps the documents; Solidara receives the result. One check covers all of an issuer's offerings.
- **Approval.** On main networks, an ERC-3643 or Stellar offering can approve an investor only after that check has passed. For the other token standards the issuer approves wallets directly on chain, and the listing shows how many approved wallets passed an identity check.
- **Sanctions.** Before any credential is filed, the platform screens the wallet against OFAC's list of sanctioned addresses on every network, and refuses if the list can't be read. Where Chainalysis' on-chain sanctions oracle exists (Arbitrum, Base, Ethereum, Optimism, Polygon and Avalanche), the investor registry also consults it on chain, and a sanctioned wallet is never verified.
- **Transfer rules.** Each offering sets its own allowed countries, lockup period, maximum balance per investor and maximum number of holders. Transfers that break a rule fail.
- **Issuer controls.** Issuers can freeze a wallet, pause the token and, on ERC-3643 offerings, recover tokens through a forced transfer under their documented terms.
- **Offering routes.** The Contract Builder prepares a Regulation D 506(c) offering for accredited investors, a Regulation S offering for investors outside the United States, or a Regulation Crowdfunding offering hosted by a licensed funding portal, with Solidara issuing the tokens after the close.

## Going live on a main network

Practice on test networks is open to every workspace. Before an offering goes live on a main network, each of these has to be in place:

1. **Company.** The issuer verifies its company through Stripe: tax ID, address and owners.
2. **Lawyer.** The issuer's securities lawyer uploads a signed letter and signs off on the exact terms, through a private link sent to the lawyer's firm email. If the terms change afterwards, the lawyer signs again.
3. **Review.** Solidara checks the lawyer's bar license and approves the offering or sends it back with a note.
4. **Authority.** The person issuing is a verified officer of the company, or a manager an officer has named.
5. **Custody.** Admin control goes to the issuer's treasury multisig.

## Networks

An issuer picks the network that fits the asset and its investors; the offering's rules travel with it.

| Network family | Networks | Settlement | Status |
| --- | --- | --- | --- |
| EVM | Arbitrum, Base, Robinhood Chain, XRPL EVM | USDC; USDG on Robinhood Chain | Live on mainnet: the full platform (ERC-3643 suite, proof-of-asset oracle, payouts) |
| EVM | Ethereum, Optimism, Polygon, Avalanche, HyperEVM | USDC | Live on mainnet for token offerings (ERC-7943, ERC-721, ERC-1155, ERC-4626) |
| Stellar | Stellar mainnet | USDC | Live on mainnet |
| Canton | Canton Network | CIP-56 tokens | Built and tested; validator approved December 16, 2026, node setup next |

Platform contracts on each EVM network are administered by a Safe multisig. On Stellar, Chainlink reads the ledger and records each offering's supply and cap on the EVM oracle, so one proof record covers both worlds.

## White-label brands

Any firm can run Solidara as its own platform: same contracts and proof system, its own name, look and customers.

- **Own domain.** Each brand serves from its own domain with its own certificate.
- **Own look.** Logo, primary color and one of five themes: light, cream, black, dark or foundation.
- **Own menu and rules.** The brand chooses which asset classes it offers, its fees, its identity-verification account and the Safe that administers its offerings.
- **One codebase.** Security fixes and new networks reach every brand at once.

Crypto 4 A Cause runs its foundation offerings this way at invest.crypto4ac.com, with a cap on total funds raised per cause.

## Business model

Solidara charges a setup fee and a subscription for the platform, a setup fee for each offering taken live, and usage fees that cover the services each issuer uses. It never takes a percentage of the money an offering raises.

| | Launch | Growth | White-label |
| --- | --- | --- | --- |
| Setup (one time) | $999 | $4,999 | $35,000 |
| Monthly (15% off yearly) | $299 | $999 | $2,999 |
| Per offering taken live, paid on chain in stablecoin | $500 | $375 | $250 |
| Live offerings | 2 | 10 | Unlimited |
| Investor identity checks included each month | 25, then $4 each | 150, then $4 each | 500, then $3 each |
| Card and bank payments with escrow | $1,500 setup + $299 a month | $1,500 setup + $299 a month | Included |

A Free plan runs every feature on test networks at no cost.

| Usage, on every paid plan | Rate |
| --- | --- |
| Escrow setup, per offering taking card or bank payments | $1,000 |
| Bank proof of income, per connected account | $250 setup + $10 a month |
| Investor bank account linked for payments | $3 each |
| Payout to holders, taken on chain by the Distributor contract; claims are free for holders | $25 flat per payout |
| Card and bank transaction fees | At the payment partner's rate |

Network gas is paid by the issuer's own wallet. Prices are in US dollars, excluding taxes.

## Security and operations

Keys that control money or rules sit with issuers and multisigs, and every operational control leaves evidence.

- **Custody.** Issuers deploy and own their tokens from their own wallets. Platform contracts are administered by a Safe multisig on each network, and deployer keys are renounced after setup.
- **Teams.** Workspace roles are owner, admin, compliance, operations and viewer. An invited colleague joins with a one-time code sent to the invited email address, so a forwarded link alone opens nothing.
- **Access.** Operators sign in with thirdweb (Google, Apple, email code or passkey) plus two-step verification; operator rights come from roles in the platform workspace, and there are no shared admin keys.
- **Infrastructure.** A host firewall, scoped SSH access, uptime monitoring with a public status page at [status.solidara.live](https://status.solidara.live), and a tested rebuild from scratch.
- **Evidence.** Security logs are kept 90 days. The console audit log and the monthly evidence exports (dependency scans and access records, collected by an automated job) are kept 7 years, with an off-site copy in a locked storage bucket.
- **Oracle trust.** Chainlink-badged integration; CRE reports are signed by a decentralized oracle network and accepted only through Chainlink's forwarder contract from Solidara's workflow owner.

## Roadmap

The platform runs on mainnet today; regulated offerings open as each go-live gate is met.

| Live now | Go-live gates | Next |
| --- | --- | --- |
| Mainnet on Arbitrum, Base, Robinhood Chain, XRPL EVM and Stellar, with token offerings on five more EVM mainnets | Legal sign-off per offering | Canton: validator node on DevNet, then MainNet |
| ERC-3643 suites on four EVM mainnets | Smart-contract audit | Accreditation checks and escrow through North Capital (integration in progress) |
| Proof of asset, with Chainlink CRE feeds in staging | Approved outside verifiers | Bank-verified income through Plaid (integration in progress) |
| Investor identity checks integrated with Didit | Production Chainlink receivers | Payouts claimed with a passkey, running on Stellar testnet at [payouts.solidara.live](https://payouts.solidara.live) |
| Payouts, IP licensing and white-label brands | | More white-label brands |

{% hint style="success" %}
Dates follow the gates rather than a calendar: each one opens when its legal, audit or partner step completes.
{% endhint %}

## The name

> A lasting base for real value on chain.

Solidara joins the Latin *solidus*, the Roman gold coin that held its value for about seven centuries, with *-ara*, a foundation or base. It names what the platform builds: a lasting base for real value on chain. Solidara is built by Solidara Tokenization, Inc., a New York corporation.

## Legal notice

{% hint style="info" %}
Solidara is software for issuers and their licensed partners. Offers and sales of securities run through registered broker-dealers, funding portals and transfer agents under the applicable exemption. This paper describes technology and is neither an offer to sell nor a solicitation to buy any security. Features, networks and fees may change.
{% endhint %}

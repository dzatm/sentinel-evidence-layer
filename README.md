# Sentinel Evidence Layer — Evidence Registry (Celo)

Open-source verification infrastructure for Celo's agent economy. A verifier
re-runs agent-generated code/flows in a sandbox, checks claims against actual
outputs, and emits an **evidence bundle** (claim file + re-run log + per-claim
verdicts + plain-language summary). This repo contains the on-chain half: a
small registry contract that anchors bundle hashes on Celo so any third party
can confirm a bundle existed at a given time and has not been altered since —
and check its verdict in one call before paying or trusting an agent
("verify-before-you-pay").

The off-chain verifier prototype is
[sentinel-delphi](https://github.com/dzatm/sentinel-delphi) (MIT).

## Contract: `SentinelEvidenceRegistry`

- `anchor(bundleHash, agentId, verdict, claimsPassed, claimsTotal, bundleURI)`
  — permissionless, one anchor per hash, immutable thereafter. `agentId` is
  the verifier's ERC-8004 agent id (0 if none declared). A `Passed` verdict
  requires all claims passed.
- `verifyBeforeYouPay(bundleHash)` — one-call check: anchored?, verdict,
  claims passed/total, timestamp, anchorer, bundle URI.
- `isAnchored(bundleHash)`, `getRecord(bundleHash)`, `totalAnchored()`,
  `bundleHashes(i)` — reads + enumeration.
- Event `BundleAnchored` for indexers.

## Develop

```bash
forge test        # 12 tests incl. fuzz
forge build
```

## Deploy

```bash
# Celo Sepolia testnet (chain 11142220)
PRIVATE_KEY=0x... ANCHOR_SAMPLE=true \
  forge script script/Deploy.s.sol:Deploy --rpc-url celo-sepolia --broadcast

# Celo mainnet (chain 42220)
PRIVATE_KEY=0x... ANCHOR_SAMPLE=true \
  forge script script/Deploy.s.sol:Deploy --rpc-url celo --broadcast --verify
```

`ANCHOR_SAMPLE=true` also anchors the sentinel-delphi sample bundle
(SHA-256 `3c3b790b…ea7001`, 1/6 claims supported → Partial) so the deployment
starts with verifiable on-chain activity. See `DEPLOY-STEPS.md` for the full
runbook (wallet, gas, ERC-8004 registration, Self Agent ID).

## Networks

| Network | Chain ID | RPC |
|---|---|---|
| Celo mainnet | 42220 | https://forno.celo.org |
| Celo Sepolia | 11142220 | https://forno.celo-sepolia.celo-testnet.org |
| Alfajores (legacy) | 44787 | https://alfajores-forno.celo-testnet.org |

## License

MIT.

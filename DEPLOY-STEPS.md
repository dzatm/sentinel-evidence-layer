# Sentinel Evidence Layer — Deployment Runbook (Prezenti Frontier pre-submission)

Goal: satisfy Prezenti Season 3 Frontier eligibility **before** submitting —
working Celo mainnet deployment + ERC-8004 registration + Self Agent ID +
first anchored bundles. Deadline **29 Dec 2026** (funds limited, apply early).

## Status (2026-12-05)

| Step | Status |
|---|---|
| Registry contract + tests | ✅ Done — `src/SentinelEvidenceRegistry.sol`, 12/12 forge tests pass |
| Local dry-run (anvil) | ✅ Done — deploy + sample-bundle anchor verified end-to-end |
| Public repo | ✅ https://github.com/dzatm/sentinel-evidence-layer |
| Celo Sepolia testnet deploy | ⏳ Blocked on faucet (see §1) |
| Celo mainnet deploy | ⏳ Needs Aa's funded wallet (see §2) |
| ERC-8004 registration | ⏳ Needs funded wallet signature (see §3) |
| Self Agent ID | ⏳ Needs Aa's phone + passport/ID scan (see §4) |
| First anchored bundles (mainnet) | ⏳ After mainnet deploy (see §5) |

Testnet wallet (fresh, testnet-only): `0x890614082540A7AfcA872D9EE4B02186CB0f7b15`
(key in `~/workspace/user/celo-testnet/private-key.txt`, mode 600 — never share).

Note on testnets: **Alfajores is being retired** (its Forno RPC no longer
responds); the current Celo testnet is **Celo Sepolia, chain ID 11142220**,
RPC `https://forno.celo-sepolia.celo-testnet.org`, explorer
https://sepolia.celoscan.io. All testnet steps below target Celo Sepolia.

---

## §1. Celo Sepolia testnet dry-run (optional but recommended)

The Celo faucet (https://faucet.celo.org) serves Celo Sepolia only. Its
browser flow is reCAPTCHA-gated; scripts must use an **API key**:

1. **Mint a faucet API key (Aa's hands, ~2 min):** sign in with GitHub at
   https://faucet.celo.org/keys → create key (format `cfk_...`, 90-day expiry,
   max 2 keys). Hand the key to Neng (store in
   `~/workspace/user/celo-testnet/faucet-api-key.txt`, mode 600).
2. **Request funds** (3 CELO per authenticated request, 10/day):
   ```bash
   curl -X POST https://faucet.celo.org/api/faucet \
     -H "Authorization: Bearer $CELO_FAUCET_API_KEY" \
     -H 'Content-Type: application/json' \
     -d '{"beneficiary":"0x890614082540A7AfcA872D9EE4B02186CB0f7b15","network":"celo-sepolia"}'
   # -> {"status":"Pending","key":"..."}  then poll:
   curl "https://faucet.celo.org/api/status?key=<key>&network=celo-sepolia"
   ```
   Alternative: Google Cloud Web3 Faucet for Celo Sepolia
   (https://cloud.google.com/application/web3/faucet/celo/sepolia) — browser +
   Google sign-in.
3. **Deploy + anchor sample bundle:**
   ```bash
   cd ~/workspace/prezenti-frontier-grant/app
   PRIVATE_KEY=$(cat ~/workspace/user/celo-testnet/private-key.txt) ANCHOR_SAMPLE=true \
     forge script script/Deploy.s.sol:Deploy --rpc-url celo-sepolia --broadcast
   ```
4. **Verify:**
   ```bash
   cast call <REGISTRY_ADDR> "totalAnchored()(uint256)" --rpc-url celo-sepolia
   cast call <REGISTRY_ADDR> "verifyBeforeYouPay(bytes32)(bool,uint8,uint32,uint32,uint64,address,string)" \
     0x3c3b790bcbbe3823f956bf39427180d8263497eb5750ea67249dfc1991ea7001 --rpc-url celo-sepolia
   ```
   Explorer: https://sepolia.celoscan.io/address/<REGISTRY_ADDR>

## §2. Celo mainnet deploy (Aa's wallet + gas)

**Wallet options (pick one):**
- **(Recommended) Fresh dedicated wallet** for this project — generate with
  `cast wallet new`, store the key in a mode-600 file, fund it with CELO.
  Keeps the project identity separate and disposable.
- An existing personal EVM wallet Aa controls (MetaMask etc.) — export/use its
  key only via secure flow; never paste in chat.
- Do **not** use the Binance Agentic Wallet (dzat.ai) for this.

**How much CELO:** Celo gas is cheap. Deploy (~300k gas) + ERC-8004 register +
a handful of anchors should cost well under 0.05 CELO at typical gas prices.
Fund **1 CELO** as a comfortable buffer. Get it via any exchange that lists
CELO (withdraw on Celo network) or a DEX swap into CELO on Celo. Note CIP-64
fee abstraction: gas can also be paid in USDm/USDC on Celo if the wallet
holds stablecoins instead.

**Deploy (run by Aa, or by Neng after Aa approves + provides the key via secure file):**
```bash
cd ~/workspace/prezenti-frontier-grant/app
PRIVATE_KEY=<mainnet key> ANCHOR_SAMPLE=true VERIFIER_AGENT_ID=<from §3, or 0> \
  forge script script/Deploy.s.sol:Deploy --rpc-url celo --broadcast --verify
```
`--verify` needs a Celoscan API key in `CELOSCAN_API_KEY` (free at
https://celoscan.io). If verification fails inline, verify afterwards:
```bash
forge verify-contract <REGISTRY_ADDR> src/SentinelEvidenceRegistry.sol:SentinelEvidenceRegistry \
  --chain celo --etherscan-api-key $CELOSCAN_API_KEY
```
Record: contract address + deploy tx hash → https://celoscan.io/address/<addr>

## §3. ERC-8004 registration (verifier agent identity)

Identity Registry (deterministic, same on 40+ chains):
- Celo mainnet: `0x8004A169FB4a3325136EB29fA0ceB6D2e539a432`
- Celo Sepolia: `0x8004A818BFB912233c491871b3d84c89A494BD9e`

The registration file is `agent.json` in this repo (host it at its GitHub raw
URL: https://raw.githubusercontent.com/dzatm/sentinel-evidence-layer/main/agent.json).

```bash
# 1) Register (agentURI = hosted agent.json). Read the agentId from the
#    `Registered` event in the receipt (NOT from the return value).
cast send 0x8004A169FB4a3325136EB29fA0ceB6D2e539a432 \
  "register(string)" \
  "https://raw.githubusercontent.com/dzatm/sentinel-evidence-layer/main/agent.json" \
  --rpc-url celo --private-key <mainnet key>

# 2) Get the receipt and find the Registered event -> agentId (ERC-721 tokenId)
cast receipt <TX_HASH> --rpc-url celo

# 3) Update agent.json: set "registrations": [{"agentId": <id>,
#    "agentRegistry": "eip155:42220:0x8004A169FB4a3325136EB29fA0ceB6D2e539a432"}]
#    and the wallet service endpoint to the deployer address; commit + push.
#    (URI stays the same GitHub raw URL, so no setAgentURI call is needed.)
```
Needs: funded wallet signature (same wallet as §2). Cost: one tx, cents.

Optional but nice: register on Celo Sepolia first as a rehearsal (same flow,
testnet registry address, faucet-funded testnet wallet).

## §4. Self Protocol Agent ID (proof-of-human) — Aa's phone required

Self Agent ID binds the agent's signing key to a ZK proof that one real human
stands behind it; the agent gets a soulbound ERC-721. Registry on Celo
mainnet: `0xaC3DF9ABf80d0F5c020C06B04Cced27763355944`
(Celo Sepolia: `0x043DaCac8b0771DD5b444bCC88f2f8BBDBEdd379`).

**This step cannot be automated by Neng:** Aa must scan his passport/ID in
the Self app on his phone (NFC), which generates the ZK proof on-device.

Flow (CLI ships with the SDK; Node 18+ or Python):
```bash
npm install -g @selfxyz/agent-sdk   # or: pip install selfxyz-agent-sdk

# Testnet rehearsal first (mock documents accepted on Celo Sepolia):
self-agent register init --mode wallet-free --network testnet
self-agent register open --session .self/session.json   # shows QR / deep link
# -> Aa scans with Self app -> proof verified on-chain -> NFT minted
self-agent register wait --session .self/session.json
self-agent register export --session .self/session.json --unsafe --print-private-key
# store the exported agent key in a mode-600 file, never commit it

# Then mainnet (real passport/ID only):
self-agent register init --mode wallet-free --network mainnet
... same scan flow ...
```
Modes: `wallet-free` = agent's own key owns the NFT (recommended here);
`linked` = Aa's wallet owns it. One human backs a bounded number of agents
(default sybil limit 1) — so this is a one-time commitment of Aa's identity
to this agent; deregistration is possible via the CLI.

Docs: https://docs.celo.org/build/agents/self-agent-id ·
https://docs.self.xyz/agent-id/register-an-agent

## §5. Anchor the first real bundles (mainnet)

1. Run sentinel-delphi on a few scripts (its `examples/` + any agent-generated
   code) to produce evidence bundles.
2. Hash each bundle file: `sha256sum evidence-bundle.json`
3. Anchor each (verdict enum: 1=Passed, 2=Failed, 3=Partial):
   ```bash
   cast send <REGISTRY_ADDR> \
     "anchor(bytes32,uint256,uint8,uint32,uint32,string)" \
     0x<BUNDLE_SHA256> <ERC8004_AGENT_ID> <VERDICT> <PASSED> <TOTAL> "<BUNDLE_URL>" \
     --rpc-url celo --private-key <mainnet key>
   ```
4. Collect tx hashes → fill the `[TO BE ADDED]` fields in
   `../PROPOSAL-DRAFT.md` (contract address, ERC-8004 ID, Self Agent ID,
   bundle tx links), then submit the Frontier form at https://prezenti.xyz.

## §6. What needs Aa (summary)

1. Faucet API key via GitHub sign-in (optional, for testnet rehearsal) — or skip testnet.
2. A funded Celo mainnet wallet (fresh dedicated wallet recommended; ~1 CELO).
3. Approval for Neng to run §2/§3/§5 commands with that wallet's key (key via
   secure mode-600 file), or Aa runs them himself.
4. Self app + passport/ID scan on his phone for §4 (testnet mock first, then mainnet).
5. Approve final proposal text, then submit (Neng can fill the form; any
   wallet-connect step is Aa's).

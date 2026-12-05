// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {SentinelEvidenceRegistry} from "../src/SentinelEvidenceRegistry.sol";

/// @notice Deploys SentinelEvidenceRegistry and (optionally) anchors a first
///         evidence bundle so the deployment has verifiable onchain activity.
///
/// Usage (Alfajores testnet dry-run):
///   PRIVATE_KEY=0x... forge script script/Deploy.s.sol:Deploy \
///     --rpc-url alfajores --broadcast
///
/// Usage (Celo mainnet):
///   PRIVATE_KEY=0x... forge script script/Deploy.s.sol:Deploy \
///     --rpc-url celo --broadcast --verify
///
/// Optional env vars:
///   ANCHOR_SAMPLE=true       also anchor the sample bundle below
///   SAMPLE_BUNDLE_HASH=0x..  bundle hash to anchor (default: sentinel-delphi
///                            sample bundle JSON SHA-256)
///   SAMPLE_BUNDLE_URI=...    bundle location (default: GitHub URL)
///   VERIFIER_AGENT_ID=123    ERC-8004 agent id to record (default: 0)
contract Deploy is Script {
    // SHA-256 of sentinel-delphi/examples/sample-bundle/evidence-bundle.json
    bytes32 internal constant DEFAULT_SAMPLE_HASH =
        0x3c3b790bcbbe3823f956bf39427180d8263497eb5750ea67249dfc1991ea7001;
    string internal constant DEFAULT_SAMPLE_URI =
        "https://github.com/dzatm/sentinel-delphi/blob/main/examples/sample-bundle/evidence-bundle.json";

    function run() external returns (SentinelEvidenceRegistry registry) {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        bool anchorSample = vm.envOr("ANCHOR_SAMPLE", false);
        bytes32 sampleHash = vm.envOr("SAMPLE_BUNDLE_HASH", DEFAULT_SAMPLE_HASH);
        string memory sampleURI = vm.envOr("SAMPLE_BUNDLE_URI", DEFAULT_SAMPLE_URI);
        uint256 agentId = vm.envOr("VERIFIER_AGENT_ID", uint256(0));

        vm.startBroadcast(deployerKey);

        registry = new SentinelEvidenceRegistry();
        console.log("SentinelEvidenceRegistry deployed at:", address(registry));
        console.log("Chain ID:", block.chainid);

        if (anchorSample) {
            // The sentinel-delphi sample bundle: 6 claims, 5 contradicted,
            // 1 supported -> overall Partial.
            registry.anchor(sampleHash, agentId, SentinelEvidenceRegistry.Verdict.Partial, 1, 6, sampleURI);
            console.log("Anchored sample bundle hash:");
            console.logBytes32(sampleHash);
        }

        vm.stopBroadcast();
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title SentinelEvidenceRegistry
/// @notice Anchors evidence-bundle hashes on Celo so any third party can confirm
///         that a verification bundle existed at a given time and has not been
///         altered since. Part of the Sentinel Evidence Layer: deterministic,
///         evidence-based verification for Celo's agent economy.
///
/// @dev A bundle is produced off-chain by a verifier (e.g. sentinel-delphi):
///      claim file + re-run log + per-claim verdicts + plain-language summary.
///      The bundle file itself lives off-chain (IPFS/HTTPS); only its hash and
///      minimal metadata are anchored here. Anchoring is permissionless and
///      each hash can be anchored exactly once, so the first anchor wins and
///      the record is immutable thereafter.
contract SentinelEvidenceRegistry {
    /// @notice Overall verdict of the verification run that produced the bundle.
    enum Verdict {
        Unknown, // never stored; zero value means "no record"
        Passed, // every claim in the bundle was supported
        Failed, // the verification failed overall
        Partial // some claims supported, some contradicted/unverified
    }

    struct Record {
        address anchorer; // wallet that anchored the bundle (the verifier)
        uint256 agentId; // ERC-8004 agent id of the verifier (0 = none declared)
        uint64 anchoredAt; // block.timestamp at anchoring
        uint64 blockNumber; // block number at anchoring
        uint32 claimsTotal; // number of claims checked in the bundle
        uint32 claimsPassed; // number of claims supported by evidence
        Verdict verdict; // overall verdict
        string bundleURI; // where the full bundle can be fetched (ipfs://, https://)
    }

    mapping(bytes32 => Record) private _records;

    /// @notice All anchored bundle hashes, in anchoring order (for enumeration).
    bytes32[] public bundleHashes;

    event BundleAnchored(
        bytes32 indexed bundleHash,
        address indexed anchorer,
        uint256 indexed agentId,
        Verdict verdict,
        uint32 claimsPassed,
        uint32 claimsTotal,
        string bundleURI
    );

    error ZeroHash();
    error AlreadyAnchored(bytes32 bundleHash);
    error InvalidVerdict();
    error InvalidClaimCounts(uint32 claimsPassed, uint32 claimsTotal);

    /// @notice Anchor an evidence bundle hash with its verdict metadata.
    /// @param bundleHash Hash (e.g. SHA-256) of the canonical bundle file.
    /// @param agentId ERC-8004 agent id of the verifier agent, or 0 if none.
    /// @param verdict Overall verdict; must not be Unknown. `Passed` requires
    ///        claimsPassed == claimsTotal and claimsTotal > 0.
    /// @param claimsPassed Number of claims supported by the evidence.
    /// @param claimsTotal Total number of claims checked.
    /// @param bundleURI Location of the full bundle (may be empty).
    function anchor(
        bytes32 bundleHash,
        uint256 agentId,
        Verdict verdict,
        uint32 claimsPassed,
        uint32 claimsTotal,
        string calldata bundleURI
    ) external {
        if (bundleHash == bytes32(0)) revert ZeroHash();
        if (_records[bundleHash].anchoredAt != 0) revert AlreadyAnchored(bundleHash);
        if (verdict == Verdict.Unknown) revert InvalidVerdict();
        if (claimsPassed > claimsTotal) revert InvalidClaimCounts(claimsPassed, claimsTotal);
        if (verdict == Verdict.Passed && (claimsTotal == 0 || claimsPassed != claimsTotal)) {
            revert InvalidClaimCounts(claimsPassed, claimsTotal);
        }

        _records[bundleHash] = Record({
            anchorer: msg.sender,
            agentId: agentId,
            anchoredAt: uint64(block.timestamp),
            blockNumber: uint64(block.number),
            claimsTotal: claimsTotal,
            claimsPassed: claimsPassed,
            verdict: verdict,
            bundleURI: bundleURI
        });
        bundleHashes.push(bundleHash);

        emit BundleAnchored(bundleHash, msg.sender, agentId, verdict, claimsPassed, claimsTotal, bundleURI);
    }

    /// @notice Whether a bundle hash has been anchored.
    function isAnchored(bytes32 bundleHash) external view returns (bool) {
        return _records[bundleHash].anchoredAt != 0;
    }

    /// @notice Full record for an anchored bundle hash (zeroed struct if absent).
    function getRecord(bytes32 bundleHash) external view returns (Record memory) {
        return _records[bundleHash];
    }

    /// @notice Verify-before-you-pay check: given the hash of a bundle an agent
    ///         presents, confirm it was anchored and read its verdict in one call.
    /// @return anchored True if the bundle hash is in the registry.
    /// @return verdict Overall verdict recorded at anchoring (Unknown if absent).
    /// @return claimsPassed Claims supported by evidence.
    /// @return claimsTotal Claims checked.
    /// @return anchoredAt Timestamp of anchoring (0 if absent).
    /// @return anchorer Wallet that anchored the bundle (address(0) if absent).
    /// @return bundleURI Where the full bundle can be fetched.
    function verifyBeforeYouPay(bytes32 bundleHash)
        external
        view
        returns (
            bool anchored,
            Verdict verdict,
            uint32 claimsPassed,
            uint32 claimsTotal,
            uint64 anchoredAt,
            address anchorer,
            string memory bundleURI
        )
    {
        Record storage r = _records[bundleHash];
        anchored = r.anchoredAt != 0;
        verdict = r.verdict;
        claimsPassed = r.claimsPassed;
        claimsTotal = r.claimsTotal;
        anchoredAt = r.anchoredAt;
        anchorer = r.anchorer;
        bundleURI = r.bundleURI;
    }

    /// @notice Total number of bundles anchored so far.
    function totalAnchored() external view returns (uint256) {
        return bundleHashes.length;
    }
}

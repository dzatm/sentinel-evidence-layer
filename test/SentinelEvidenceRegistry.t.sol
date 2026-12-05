// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {SentinelEvidenceRegistry} from "../src/SentinelEvidenceRegistry.sol";

contract SentinelEvidenceRegistryTest is Test {
    SentinelEvidenceRegistry internal registry;

    address internal verifier = address(0xA11CE);
    address internal otherAgent = address(0xB0B);

    // SHA-256 of the sentinel-delphi sample evidence bundle (JSON), used as a
    // realistic bundle hash fixture.
    bytes32 internal sampleHash = 0x3c3b790bcbbe3823f956bf39427180d8263497eb5750ea67249dfc1991ea7001;
    string internal sampleURI =
        "https://github.com/dzatm/sentinel-delphi/blob/main/examples/sample-bundle/evidence-bundle.json";

    function setUp() public {
        registry = new SentinelEvidenceRegistry();
        vm.warp(1_765_000_000); // fixed timestamp for deterministic assertions
        vm.roll(12_345_678);
    }

    function testAnchorStoresRecord() public {
        vm.prank(verifier);
        registry.anchor(sampleHash, 42, SentinelEvidenceRegistry.Verdict.Partial, 1, 6, sampleURI);

        SentinelEvidenceRegistry.Record memory r = registry.getRecord(sampleHash);
        assertEq(r.anchorer, verifier);
        assertEq(r.agentId, 42);
        assertEq(r.anchoredAt, 1_765_000_000);
        assertEq(r.blockNumber, 12_345_678);
        assertEq(r.claimsTotal, 6);
        assertEq(r.claimsPassed, 1);
        assertEq(uint8(r.verdict), uint8(SentinelEvidenceRegistry.Verdict.Partial));
        assertEq(r.bundleURI, sampleURI);
        assertTrue(registry.isAnchored(sampleHash));
        assertEq(registry.totalAnchored(), 1);
        assertEq(registry.bundleHashes(0), sampleHash);
    }

    function testAnchorEmitsEvent() public {
        vm.expectEmit(true, true, true, true);
        emit SentinelEvidenceRegistry.BundleAnchored(
            sampleHash, verifier, 42, SentinelEvidenceRegistry.Verdict.Passed, 6, 6, sampleURI
        );
        vm.prank(verifier);
        registry.anchor(sampleHash, 42, SentinelEvidenceRegistry.Verdict.Passed, 6, 6, sampleURI);
    }

    function testDoubleAnchorReverts() public {
        vm.prank(verifier);
        registry.anchor(sampleHash, 42, SentinelEvidenceRegistry.Verdict.Partial, 1, 6, sampleURI);

        vm.expectRevert(abi.encodeWithSelector(SentinelEvidenceRegistry.AlreadyAnchored.selector, sampleHash));
        vm.prank(otherAgent); // even a different anchorer cannot re-anchor
        registry.anchor(sampleHash, 7, SentinelEvidenceRegistry.Verdict.Passed, 6, 6, "ipfs://other");
    }

    function testZeroHashReverts() public {
        vm.expectRevert(SentinelEvidenceRegistry.ZeroHash.selector);
        registry.anchor(bytes32(0), 0, SentinelEvidenceRegistry.Verdict.Failed, 0, 1, "");
    }

    function testUnknownVerdictReverts() public {
        vm.expectRevert(SentinelEvidenceRegistry.InvalidVerdict.selector);
        registry.anchor(sampleHash, 0, SentinelEvidenceRegistry.Verdict.Unknown, 0, 0, "");
    }

    function testClaimsPassedExceedsTotalReverts() public {
        vm.expectRevert(abi.encodeWithSelector(SentinelEvidenceRegistry.InvalidClaimCounts.selector, 7, 6));
        registry.anchor(sampleHash, 0, SentinelEvidenceRegistry.Verdict.Partial, 7, 6, "");
    }

    function testPassedVerdictRequiresAllClaimsPassed() public {
        vm.expectRevert(abi.encodeWithSelector(SentinelEvidenceRegistry.InvalidClaimCounts.selector, 5, 6));
        registry.anchor(sampleHash, 0, SentinelEvidenceRegistry.Verdict.Passed, 5, 6, "");
    }

    function testPassedVerdictRequiresNonZeroClaims() public {
        vm.expectRevert(abi.encodeWithSelector(SentinelEvidenceRegistry.InvalidClaimCounts.selector, 0, 0));
        registry.anchor(sampleHash, 0, SentinelEvidenceRegistry.Verdict.Passed, 0, 0, "");
    }

    function testVerifyBeforeYouPayUnanchored() public view {
        (
            bool anchored,
            SentinelEvidenceRegistry.Verdict verdict,
            uint32 passed,
            uint32 total,
            uint64 anchoredAt,
            address anchorer,
            string memory uri
        ) = registry.verifyBeforeYouPay(sampleHash);
        assertFalse(anchored);
        assertEq(uint8(verdict), uint8(SentinelEvidenceRegistry.Verdict.Unknown));
        assertEq(passed, 0);
        assertEq(total, 0);
        assertEq(anchoredAt, 0);
        assertEq(anchorer, address(0));
        assertEq(uri, "");
    }

    function testVerifyBeforeYouPayAnchored() public {
        vm.prank(verifier);
        registry.anchor(sampleHash, 42, SentinelEvidenceRegistry.Verdict.Failed, 0, 6, sampleURI);

        (
            bool anchored,
            SentinelEvidenceRegistry.Verdict verdict,
            uint32 passed,
            uint32 total,
            uint64 anchoredAt,
            address anchorer,
            string memory uri
        ) = registry.verifyBeforeYouPay(sampleHash);
        assertTrue(anchored);
        assertEq(uint8(verdict), uint8(SentinelEvidenceRegistry.Verdict.Failed));
        assertEq(passed, 0);
        assertEq(total, 6);
        assertEq(anchoredAt, 1_765_000_000);
        assertEq(anchorer, verifier);
        assertEq(uri, sampleURI);
    }

    function testMultipleAnchorsEnumerate() public {
        bytes32 h1 = keccak256("bundle-1");
        bytes32 h2 = keccak256("bundle-2");
        registry.anchor(h1, 1, SentinelEvidenceRegistry.Verdict.Passed, 3, 3, "ipfs://1");
        registry.anchor(h2, 2, SentinelEvidenceRegistry.Verdict.Partial, 2, 3, "ipfs://2");
        assertEq(registry.totalAnchored(), 2);
        assertEq(registry.bundleHashes(0), h1);
        assertEq(registry.bundleHashes(1), h2);
    }

    function testFuzzAnchorAnyNonZeroHash(bytes32 h, uint256 agentId) public {
        vm.assume(h != bytes32(0));
        registry.anchor(h, agentId, SentinelEvidenceRegistry.Verdict.Partial, 1, 2, "");
        assertTrue(registry.isAnchored(h));
        SentinelEvidenceRegistry.Record memory r = registry.getRecord(h);
        assertEq(r.agentId, agentId);
        assertEq(r.anchorer, address(this));
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {InvestorRegistry} from "../src/compliance/InvestorRegistry.sol";
import {PermissionedToken} from "../src/tokens/PermissionedToken.sol";
import {PrimarySale} from "../src/sale/PrimarySale.sol";
import {AssetOracle} from "../src/oracle/AssetOracle.sol";
import {Distributor} from "../src/distribution/Distributor.sol";
import {TestUSD} from "../src/test-helpers/TestUSD.sol";

/// @notice Property tests for the money paths: primary sales, proof-of-asset gating and holder payouts.
contract FuzzTest is Test {
    bytes32 constant REAL_ESTATE = keccak256("real-estate");
    bytes32 constant TITLE = keccak256("TITLE");
    bytes32 constant VALUATION = keccak256("VALUATION");
    bytes32 constant DOC = keccak256("the deed pdf");
    uint64 constant TITLE_MAX = 365 days;
    uint64 constant VALUATION_MAX = 180 days;

    address admin = makeAddr("admin");
    address platform = makeAddr("platform");
    address treasury = makeAddr("treasury");
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address titleCo = makeAddr("titleCo");
    address appraiser = makeAddr("appraiser");
    address appraiser2 = makeAddr("appraiser2");

    InvestorRegistry registry;
    PermissionedToken token;
    TestUSD usd;
    AssetOracle oracle;
    Distributor distributor;

    function setUp() public {
        vm.warp(1_800_000_000);
        registry = new InvestorRegistry(admin, admin, address(0));
        token = new PermissionedToken(
            PermissionedToken.Config("Oak Ridge", "OAKR", 18, type(uint128).max, admin, address(registry), "", address(0))
        );
        usd = new TestUSD();
        vm.startPrank(admin);
        registry.setInvestor(alice, true, 840, 0);
        registry.setInvestor(bob, true, 840, 0);
        vm.stopPrank();

        oracle = new AssetOracle(platform);
        vm.startPrank(platform);
        oracle.setMaxValidity(TITLE, TITLE_MAX);
        oracle.setMaxValidity(VALUATION, VALUATION_MAX);
        bytes32[] memory kinds = new bytes32[](2);
        kinds[0] = TITLE;
        kinds[1] = VALUATION;
        oracle.setClassRequirements(REAL_ESTATE, kinds);
        oracle.setVerifier(titleCo, true, "Acme Title");
        oracle.setVerifierKind(titleCo, TITLE, true);
        oracle.setVerifier(appraiser, true, "Appraiser One");
        oracle.setVerifierKind(appraiser, VALUATION, true);
        oracle.setVerifier(appraiser2, true, "Appraiser Two");
        oracle.setVerifierKind(appraiser2, VALUATION, true);
        vm.stopPrank();
        vm.prank(admin);
        oracle.register(address(token), REAL_ESTATE, kinds);

        distributor = new Distributor(platform, platform);
        vm.prank(platform);
        distributor.setPayoutToken(address(usd), true, 25e6);
    }

    // ---------------------------------------------------------------- helpers

    function _sale(uint256 price, uint256 cap, uint16 feeBps, address oracle_) internal returns (PrimarySale sale) {
        sale = new PrimarySale(
            PrimarySale.Config({
                token: address(token),
                payToken: address(usd),
                treasury: treasury,
                admin: admin,
                price: price,
                cap: cap,
                minPurchase: 0,
                startsAt: uint64(block.timestamp),
                endsAt: 0,
                feeRecipient: platform,
                feeBps: feeBps,
                oracle: oracle_
            })
        );
        bytes32 minter = token.MINTER_ROLE();
        vm.prank(admin);
        token.grantRole(minter, address(sale));
    }

    function _attest(address v, bytes32 kind, AssetOracle.Result r, uint64 ttl) internal {
        vm.prank(v);
        oracle.attest(AssetOracle.AttestInput(address(token), kind, r, uint64(block.timestamp) + ttl, 0, DOC, "ipfs://doc"));
    }

    function _leaf(uint256 index, address account, uint256 amount) internal pure returns (bytes32) {
        return keccak256(bytes.concat(keccak256(abi.encode(index, account, amount))));
    }

    function _pair(bytes32 a, bytes32 b) internal pure returns (bytes32) {
        return a < b ? keccak256(abi.encode(a, b)) : keccak256(abi.encode(b, a));
    }

    function _proof(bytes32 sibling) internal pure returns (bytes32[] memory p) {
        p = new bytes32[](1);
        p[0] = sibling;
    }

    // ---------------------------------------------------------------- PrimarySale

    /// Every purchase charges exactly quote(tokens), splits it between platform and treasury with nothing left in
    /// the sale, rounds in the issuer's favor, and mints exactly what was paid for.
    function testFuzz_saleConservesFundsAndRoundsUp(uint256 price, uint256 tokens, uint16 feeBps) public {
        price = bound(price, 1, 1_000_000e6); // up to $1M per whole token
        feeBps = uint16(bound(feeBps, 0, 1_000));
        tokens = bound(tokens, 1, 1_000_000e18);
        PrimarySale sale = _sale(price, 1_000_000e18, feeBps, address(0));

        uint256 cost = sale.quote(tokens);
        assertGe(cost * 1e18, tokens * price, "rounds against the issuer");
        assertLt(cost * 1e18, tokens * price + 1e18, "rounds up by more than one unit");

        deal(address(usd), alice, cost);
        vm.startPrank(alice);
        usd.approve(address(sale), cost);
        uint256 paid = sale.buy(tokens);
        vm.stopPrank();

        uint256 fee = (cost * feeBps) / 10_000;
        assertEq(paid, cost);
        assertEq(usd.balanceOf(alice), 0);
        assertEq(usd.balanceOf(platform), fee);
        assertEq(usd.balanceOf(treasury), cost - fee);
        assertEq(usd.balanceOf(address(sale)), 0, "sale holds funds");
        assertEq(token.balanceOf(alice), tokens);
        assertEq(sale.sold(), tokens);
        assertEq(sale.raised(), cost);
    }

    /// Two buyers can never mint past the cap, whatever they ask for.
    function testFuzz_saleNeverMintsPastCap(uint256 cap, uint256 a, uint256 b) public {
        cap = bound(cap, 1, 1_000_000e18);
        a = bound(a, 1, 2_000_000e18);
        b = bound(b, 1, 2_000_000e18);
        PrimarySale sale = _sale(1e6, cap, 0, address(0));
        deal(address(usd), alice, type(uint128).max);
        deal(address(usd), bob, type(uint128).max);
        vm.prank(alice);
        usd.approve(address(sale), type(uint256).max);
        vm.prank(bob);
        usd.approve(address(sale), type(uint256).max);

        vm.prank(alice);
        if (a > cap) {
            vm.expectRevert(abi.encodeWithSelector(PrimarySale.SoldOut.selector, a, cap));
            sale.buy(a);
        } else {
            sale.buy(a);
        }
        uint256 left = sale.remaining();
        vm.prank(bob);
        if (left == 0) {
            vm.expectRevert(PrimarySale.NotOpen.selector);
            sale.buy(b);
        } else if (b > left) {
            vm.expectRevert(abi.encodeWithSelector(PrimarySale.SoldOut.selector, b, left));
            sale.buy(b);
        } else {
            sale.buy(b);
        }
        assertLe(sale.sold(), cap);
        assertEq(token.totalSupply(), sale.sold());
    }

    /// Nobody outside the investor registry can buy.
    function testFuzz_unverifiedBuyerCannotBuy(address buyer, uint256 tokens) public {
        vm.assume(buyer != alice && buyer != bob && buyer != address(0));
        tokens = bound(tokens, 1, 1_000e18);
        PrimarySale sale = _sale(1e6, 1_000_000e18, 0, address(0));
        deal(address(usd), buyer, 1_000_000e6);
        vm.startPrank(buyer);
        usd.approve(address(sale), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(PrimarySale.NotVerified.selector, buyer));
        sale.buy(tokens);
        vm.stopPrank();
        assertEq(token.balanceOf(buyer), 0);
    }

    /// A gated sale sells only while every required check is current; it stops at the first expiry.
    function testFuzz_gatedSaleStopsWhenProofExpires(uint64 titleTtl, uint64 valuationTtl, uint64 later) public {
        titleTtl = uint64(bound(titleTtl, 1, TITLE_MAX));
        valuationTtl = uint64(bound(valuationTtl, 1, VALUATION_MAX));
        later = uint64(bound(later, 0, TITLE_MAX + 1));
        PrimarySale sale = _sale(1e6, 1_000_000e18, 0, address(oracle));
        _attest(titleCo, TITLE, AssetOracle.Result.Pass, titleTtl);
        _attest(appraiser, VALUATION, AssetOracle.Result.Pass, valuationTtl);

        vm.warp(block.timestamp + later);
        bool current = later <= titleTtl && later <= valuationTtl;
        assertEq(oracle.isVerified(address(token)), current);

        deal(address(usd), alice, 1e6);
        vm.startPrank(alice);
        usd.approve(address(sale), 1e6);
        if (!current) vm.expectRevert(PrimarySale.AssetNotVerified.selector);
        sale.buy(1e18);
        vm.stopPrank();
        assertEq(token.balanceOf(alice), current ? 1e18 : 0);
    }

    // ---------------------------------------------------------------- AssetOracle

    /// A verifier can never sign a check that runs past its kind's maximum validity.
    function testFuzz_attestationValidityIsBounded(uint64 ttl) public {
        vm.prank(titleCo);
        uint64 until = uint64(block.timestamp) + uint64(bound(ttl, 0, type(uint32).max));
        if (until <= block.timestamp || until > block.timestamp + TITLE_MAX) {
            vm.expectRevert(
                abi.encodeWithSelector(AssetOracle.BadValidity.selector, until, uint64(block.timestamp) + TITLE_MAX)
            );
        }
        oracle.attest(AssetOracle.AttestInput(address(token), TITLE, AssetOracle.Result.Pass, until, 0, DOC, "ipfs://doc"));
    }

    /// No verifier shopping: a current Fail stands against every other verifier until it expires,
    /// while the verifier who failed it can clear it at any time.
    function testFuzz_failStandsAgainstOtherVerifiers(uint64 failTtl, uint64 later, bool sameVerifier) public {
        failTtl = uint64(bound(failTtl, 1, VALUATION_MAX));
        later = uint64(bound(later, 0, VALUATION_MAX * 2));
        _attest(titleCo, TITLE, AssetOracle.Result.Pass, TITLE_MAX);
        _attest(appraiser, VALUATION, AssetOracle.Result.Fail, failTtl);
        assertFalse(oracle.isVerified(address(token)));

        vm.warp(block.timestamp + later);
        address clearer = sameVerifier ? appraiser : appraiser2;
        bool blocked = !sameVerifier && later <= failTtl;
        if (blocked) {
            vm.expectRevert(
                abi.encodeWithSelector(AssetOracle.FailStandsUntil.selector, appraiser, uint64(block.timestamp - later) + failTtl)
            );
        }
        _attest(clearer, VALUATION, AssetOracle.Result.Pass, 1 days);
        bool titleCurrent = later <= TITLE_MAX;
        assertEq(oracle.isVerified(address(token)), !blocked && titleCurrent);
    }

    /// Removing a verifier withdraws every check it signed.
    function testFuzz_removedVerifierChecksStopCounting(uint64 ttl) public {
        ttl = uint64(bound(ttl, 1, VALUATION_MAX));
        _attest(titleCo, TITLE, AssetOracle.Result.Pass, TITLE_MAX);
        _attest(appraiser, VALUATION, AssetOracle.Result.Pass, ttl);
        assertTrue(oracle.isVerified(address(token)));
        vm.prank(platform);
        oracle.setVerifier(appraiser, false, "Appraiser One");
        assertFalse(oracle.isVerified(address(token)));
    }

    // ---------------------------------------------------------------- Distributor

    function _fund(uint256 aliceAmt, uint256 bobAmt) internal returns (uint256 id, bytes32 la, bytes32 lb) {
        la = _leaf(0, alice, aliceAmt);
        lb = _leaf(1, bob, bobAmt);
        uint256 total = aliceAmt + bobAmt;
        deal(address(usd), admin, total + 25e6);
        vm.startPrank(admin);
        usd.approve(address(distributor), total + 25e6);
        id = distributor.createDistribution(
            address(token), IERC20(address(usd)), _pair(la, lb), total, uint64(block.number), uint64(block.timestamp + 30 days), "Q1 rent", 25e6
        );
        vm.stopPrank();
    }

    /// Holders get exactly their leaf, once, and the contract never pays out more than it was funded.
    function testFuzz_payoutClaimsExactlyOnce(uint256 aliceAmt, uint256 bobAmt, address relayer) public {
        aliceAmt = bound(aliceAmt, 1, 1e15);
        bobAmt = bound(bobAmt, 1, 1e15);
        (uint256 id, bytes32 la, bytes32 lb) = _fund(aliceAmt, bobAmt);
        assertEq(usd.balanceOf(platform), 25e6, "flat fee on top");
        assertEq(usd.balanceOf(address(distributor)), aliceAmt + bobAmt);

        vm.prank(relayer); // anyone may relay; funds still go to the holder
        distributor.claim(id, 0, alice, aliceAmt, _proof(lb));
        assertEq(usd.balanceOf(alice), aliceAmt);

        vm.expectRevert(Distributor.AlreadyClaimed.selector);
        distributor.claim(id, 0, alice, aliceAmt, _proof(lb));

        vm.expectRevert(Distributor.InvalidProof.selector);
        distributor.claim(id, 1, bob, bobAmt + 1, _proof(la));

        distributor.claim(id, 1, bob, bobAmt, _proof(la));
        assertEq(usd.balanceOf(bob), bobAmt);
        assertEq(usd.balanceOf(address(distributor)), 0);
        assertEq(distributor.distribution(id).claimed, aliceAmt + bobAmt);
    }

    /// After the deadline the funder gets back exactly what was not claimed, and nothing can be claimed after.
    function testFuzz_sweepReturnsOnlyUnclaimed(uint256 aliceAmt, uint256 bobAmt, bool aliceClaims) public {
        aliceAmt = bound(aliceAmt, 1, 1e15);
        bobAmt = bound(bobAmt, 1, 1e15);
        (uint256 id,, bytes32 lb) = _fund(aliceAmt, bobAmt);
        if (aliceClaims) distributor.claim(id, 0, alice, aliceAmt, _proof(lb));

        vm.expectRevert(Distributor.DeadlineNotPassed.selector);
        distributor.sweep(id);

        vm.warp(block.timestamp + 30 days + 1);
        distributor.sweep(id);
        assertEq(usd.balanceOf(admin), aliceClaims ? bobAmt : aliceAmt + bobAmt);
        assertEq(usd.balanceOf(address(distributor)), 0);

        vm.expectRevert(Distributor.DeadlinePassed.selector);
        distributor.claim(id, 0, alice, aliceAmt, _proof(lb));
        distributor.sweep(id); // a second sweep pays nothing
        assertEq(usd.balanceOf(admin), aliceClaims ? bobAmt : aliceAmt + bobAmt);
    }

    /// Only the token's admin can fund a payout for it, and a fee raise above maxFee is refused.
    function testFuzz_onlyTokenAdminFundsAndFeeIsCapped(address caller, uint256 newFee) public {
        vm.assume(caller != admin);
        vm.prank(caller);
        vm.expectRevert(abi.encodeWithSelector(Distributor.NotTokenAdmin.selector, caller));
        distributor.createDistribution(
            address(token), IERC20(address(usd)), bytes32(uint256(1)), 1e6, 0, uint64(block.timestamp + 1 days), "", 25e6
        );

        newFee = bound(newFee, 25e6 + 1, type(uint128).max);
        vm.prank(platform);
        distributor.setPayoutToken(address(usd), true, newFee);
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(Distributor.FeeAboveMax.selector, newFee, 25e6));
        distributor.createDistribution(
            address(token), IERC20(address(usd)), bytes32(uint256(1)), 1e6, 0, uint64(block.timestamp + 1 days), "", 25e6
        );
    }
}

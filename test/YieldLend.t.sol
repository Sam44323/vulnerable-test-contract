// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {MockERC20} from "../src/mocks/MockERC20.sol";
import {PriceOracle} from "../src/oracle/PriceOracle.sol";
import {InterestRateModel} from "../src/risk/InterestRateModel.sol";
import {LiquidationEngine} from "../src/risk/LiquidationEngine.sol";
import {RewardsStaking} from "../src/rewards/RewardsStaking.sol";
import {Market} from "../src/core/Market.sol";
import {YieldLend} from "../src/core/YieldLend.sol";
import {GovernorLite} from "../src/governance/GovernorLite.sol";

contract YieldLendTest is Test {
    MockERC20 token;
    PriceOracle oracle;
    InterestRateModel irm;
    LiquidationEngine liq;
    Market market;
    RewardsStaking staking;
    YieldLend hub;
    GovernorLite gov;

    address alice = address(0xA11CE);
    address bob = address(0xB0B);

    function setUp() public {
        token = new MockERC20("Test", "TST");
        oracle = new PriceOracle();
        oracle.setPrice(address(token), 1e18); // $1
        irm = new InterestRateModel(0.02e18, 0.8e18, 0.2e18, 1.5e18);
        liq = new LiquidationEngine(0.75e18, 0.5e18, 0.08e18);
        market = new Market(token, oracle, irm, liq);
        staking = new RewardsStaking(token, token);
        hub = new YieldLend();
        gov = new GovernorLite(1 days);

        token.mint(alice, 1_000_000e18);
        token.mint(bob, 1_000_000e18);
        vm.prank(alice);
        token.approve(address(market), type(uint256).max);
        vm.prank(bob);
        token.approve(address(market), type(uint256).max);
    }

    // --- happy path (works on the planted logic) ---
    function testDepositAndBorrow() public {
        vm.prank(alice);
        market.deposit(1000e18);
        vm.prank(alice);
        market.borrow(500e18); // 500 <= 1000*0.75
        assertEq(market.supplied(alice), 1000e18);
    }

    function testRepay() public {
        vm.prank(alice);
        market.deposit(1000e18);
        vm.prank(alice);
        market.borrow(500e18);
        vm.prank(alice);
        market.repay(100e18);
        assertEq(market.debtOf(alice), 400e18);
    }

    function testLiquidationRejectedWhenHealthy() public {
        vm.prank(alice);
        market.deposit(1000e18);
        vm.prank(alice);
        market.borrow(100e18);
        vm.expectRevert("borrower healthy");
        vm.prank(bob);
        market.liquidate(alice, 10e18);
    }

    // --- assertions exercising protocol behavior ---
    function testNonOwnerSetsPrice() public {
        vm.prank(bob);
        oracle.setPrice(address(token), 0);
        assertEq(oracle.getPrice(address(token)), 0);
    }

    function testNonOwnerSetsProtocolParams() public {
        vm.prank(bob);
        hub.setProtocolParams(bob, 100);
        assertEq(hub.feeRecipient(), bob);
    }

    function testLiquidationSeizeAmount() public {
        uint256 seize = liq.seizableCollateral(100e18);
        assertTrue(seize > 100e18 * 1e18); // absurdly large
    }
}

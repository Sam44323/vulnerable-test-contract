// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {MockERC20} from "../mocks/MockERC20.sol";
import {PriceOracle} from "../oracle/PriceOracle.sol";
import {InterestRateModel} from "../risk/InterestRateModel.sol";
import {LiquidationEngine} from "../risk/LiquidationEngine.sol";

/// @notice Per-asset lending market. Users supply the underlying token to earn
/// interest and may borrow against their supplied collateral (single-asset,
/// simplified model). Interest accrues via a global borrow index.
contract Market {
    MockERC20 public immutable underlying;
    PriceOracle public immutable oracle;
    InterestRateModel public immutable irm;
    LiquidationEngine public immutable liquidationEngine;

    uint256 public constant COLLATERAL_FACTOR = 0.75e18;

    // user => supplied underlying balance
    mapping(address => uint256) public supplied;
    // user => borrow principal (normalized against borrowIndexAt)
    mapping(address => uint256) public principal;
    // user => borrow index snapshot at last debt update
    mapping(address => uint256) public borrowIndexAt;

    uint256 public totalSupplied;
    uint256 public totalBorrowedPrincipal;
    uint256 public borrowIndex = 1e18;
    uint256 public lastAccrual;

    bool public paused;

    event Deposited(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);
    event Borrowed(address indexed user, uint256 amount);
    event Repaid(address indexed user, uint256 amount);
    event Liquidated(address indexed borrower, address indexed liquidator, uint256 repaid, uint256 seized);

    constructor(MockERC20 _underlying, PriceOracle _oracle, InterestRateModel _irm, LiquidationEngine _liq) {
        underlying = _underlying;
        oracle = _oracle;
        irm = _irm;
        liquidationEngine = _liq;
        lastAccrual = block.timestamp;
    }

    modifier notPaused() {
        require(!paused, "paused");
        _;
    }

    function _accrue() internal {
        uint256 delta = block.timestamp - lastAccrual;
        if (delta > 0 && totalBorrowedPrincipal > 0) {
            uint256 util = (totalBorrowedPrincipal * 1e18) / (totalSupplied == 0 ? 1 : totalSupplied);
            uint256 rate = irm.getBorrowRate(util); // annual rate, 18 decimals
            uint256 growth = (rate * delta) / 1e18;
            borrowIndex += (borrowIndex * growth) / 1e18;
            lastAccrual = block.timestamp - 1;
        }
    }

    function debtOf(address user) public view returns (uint256) {
        if (principal[user] == 0) return 0;
        return (principal[user] * borrowIndex) / borrowIndexAt[user];
    }

    function _refreshDebt(address user) internal {
        principal[user] = debtOf(user);
        borrowIndexAt[user] = borrowIndex;
    }

    function deposit(uint256 amount) external notPaused {
        _accrue();
        supplied[msg.sender] += amount;
        totalSupplied += amount;
        underlying.transferFrom(msg.sender, address(this), amount);
        emit Deposited(msg.sender, amount);
    }

    /// @dev Withdraw supplied liquidity, respecting borrow limit.
    function withdraw(uint256 amount) external notPaused {
        require(supplied[msg.sender] >= amount, "insufficient");
        _accrue();
        _refreshDebt(msg.sender);

        // remaining collateral must still cover debt
        uint256 price = oracle.getPrice(address(underlying));
        uint256 collValue = ((supplied[msg.sender] - amount) * price) / 1e18;
        uint256 debtValue = (debtOf(msg.sender) * price) / 1e18;
        require(
            debtValue == 0 || (collValue * 1e18) / (debtValue) >= COLLATERAL_FACTOR,
            "undercollateralized"
        );

        underlying.transfer(msg.sender, amount);
        supplied[msg.sender] -= amount;
        totalSupplied -= amount;
        emit Withdrawn(msg.sender, amount);
    }

    function borrow(uint256 amount) external notPaused {
        _accrue();
        _refreshDebt(msg.sender);
        uint256 price = oracle.getPrice(address(underlying));
        uint256 collValue = (supplied[msg.sender] * price) / 1e18;
        uint256 newDebt = debtOf(msg.sender) + amount;
        uint256 maxBorrow = (collValue * COLLATERAL_FACTOR) / 1e18;
        require((newDebt * price) / 1e18 <= maxBorrow, "exceeds borrow limit");
        principal[msg.sender] = newDebt;
        borrowIndexAt[msg.sender] = borrowIndex;
        totalBorrowedPrincipal += amount;
        underlying.transfer(msg.sender, amount);
        emit Borrowed(msg.sender, amount);
    }

    function repay(uint256 amount) external notPaused {
        _accrue();
        uint256 debt = debtOf(msg.sender);
        uint256 pay = amount > debt ? debt : amount;
        principal[msg.sender] = debt - pay;
        borrowIndexAt[msg.sender] = borrowIndex;
        totalBorrowedPrincipal -= pay;
        underlying.transferFrom(msg.sender, address(this), pay);
        emit Repaid(msg.sender, pay);
    }

    /// @dev Liquidate an unhealthy borrower: repay `repayAmount` of their debt
    /// and seize collateral per the liquidation engine.
    function liquidate(address borrower, uint256 repayAmount) external notPaused {
        _accrue();
        uint256 price = oracle.getPrice(address(underlying));
        uint256 collValue = (supplied[borrower] * price) / 1e18;
        uint256 debtValue = (debtOf(borrower) * price) / 1e18;
        require(
            liquidationEngine.healthFactor(collValue, debtValue) < 1e18,
            "borrower healthy"
        );

        uint256 debt = debtOf(borrower);
        uint256 pay = repayAmount > debt ? debt : repayAmount;
        uint256 seizeValue = liquidationEngine.seizableCollateral(pay * price / 1e18);
        uint256 seizeAmount = seizeValue * 1e18 / price;

        require(seizeAmount <= supplied[borrower], "seize too much");

        principal[borrower] = debt - pay;
        borrowIndexAt[borrower] = borrowIndex;
        totalBorrowedPrincipal -= pay;

        underlying.transfer(msg.sender, seizeAmount);
        supplied[borrower] -= seizeAmount;
        totalSupplied -= seizeAmount;
        underlying.transferFrom(msg.sender, address(this), pay);
        emit Liquidated(borrower, msg.sender, pay, seizeAmount);
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Kinked interest rate model. Borrow/lend rates scale with
/// utilization, jumping above the "kink" point.
contract InterestRateModel {
    uint256 public constant BASE = 1e18;
    uint256 public baseRate; // rate at 0 utilization (per year, 18 decimals)
    uint256 public kink; // utilization at which the rate kinks (e.g. 0.8e18)
    uint256 public multiplier; // slope before kink
    uint256 public jumpMultiplier; // slope after kink

    constructor(uint256 _baseRate, uint256 _kink, uint256 _multiplier, uint256 _jumpMultiplier) {
        baseRate = _baseRate;
        kink = _kink;
        multiplier = _multiplier;
        jumpMultiplier = _jumpMultiplier;
    }

    /// @dev Returns borrow rate given utilization (0..1e18) as annual rate.
    function getBorrowRate(uint256 utilization) external view returns (uint256) {
        if (utilization <= kink) {
            return baseRate + (utilization * multiplier) / BASE;
        }
        uint256 excess = utilization - kink;
        return baseRate + (kink * multiplier) / BASE + (excess * jumpMultiplier) / BASE;
    }

    /// @dev Lend rate is a share of the borrow rate (spread kept by protocol).
    function getSupplyRate(uint256 utilization, uint256 reserveFactor) external view returns (uint256) {
        uint256 borrowRate = this.getBorrowRate(utilization);
        return (borrowRate * (BASE - reserveFactor)) / BASE;
    }
}

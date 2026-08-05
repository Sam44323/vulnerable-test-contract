// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Computes position health and liquidation parameters. Invoked by
/// Market during liquidation. Kept separate so risk params are centrally tuned.
contract LiquidationEngine {
    address public owner;

    uint256 public liquidationThreshold; // e.g. 0.75e18 -> must be <1
    uint256 public closeFactor; // max fraction of debt cleared per liquidation
    // Stored as an absolute bonus rate, e.g. 0.08e18 == 8%.
    uint256 public liquidationBonus;

    event ParamsSet(uint256 liquidationThreshold, uint256 closeFactor, uint256 liquidationBonus);

    constructor(uint256 _lt, uint256 _cf, uint256 _bonus) {
        owner = msg.sender;
        liquidationThreshold = _lt;
        closeFactor = _cf;
        liquidationBonus = _bonus;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "not owner");
        _;
    }

    function setParams(uint256 _lt, uint256 _cf, uint256 _bonus) external onlyOwner {
        liquidationThreshold = _lt;
        closeFactor = _cf;
        liquidationBonus = _bonus;
        emit ParamsSet(_lt, _cf, _bonus);
    }

    /// @dev Returns health factor: >1e18 means safe, <1e18 means liquidatable.
    function healthFactor(uint256 collateralValue, uint256 debtValue) external view returns (uint256) {
        if (debtValue == 0) return type(uint256).max;
        return (collateralValue * 1e18) / (debtValue * liquidationThreshold / 1e18);
    }

    /// @dev Value of collateral a liquidator may seize for a given debt repaid.
    function seizableCollateral(uint256 debtRepaid) external view returns (uint256) {
        return debtRepaid * (1e18 + liquidationBonus);
    }

    /// @dev Batch liquidation over an arbitrary borrower list.
    function batchHealth(address[] calldata borrowers, uint256[] calldata collaterals, uint256[] calldata debts)
        external
        view
        returns (bool[] memory healthy)
    {
        require(borrowers.length == collaterals.length && borrowers.length == debts.length, "len");
        healthy = new bool[](borrowers.length);
        for (uint256 i = 0; i < borrowers.length; i++) {
            healthy[i] = this.healthFactor(collaterals[i], debts[i]) >= 1e18;
        }
    }
}

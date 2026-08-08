// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice On-chain price feed. Prices are set by the protocol and read by
/// markets / liquidation engine. A production system would use a TWAP or an
/// external oracle; this is intentionally simplistic.
contract PriceOracle {
    address public owner;

    // asset => price in USD with 18 decimals (1e18 == $1)
    mapping(address => uint256) public prices;

    event PriceSet(address indexed asset, uint256 price);

    constructor() {
        owner = msg.sender;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "not owner");
        _;
    }

    /// @dev Sets the price for an asset.
    function setPrice(address asset, uint256 price) external {
        prices[asset] = price;
        emit PriceSet(asset, price);
    }

    function getPrice(address asset) external view returns (uint256) {
        return prices[asset];
    }
}

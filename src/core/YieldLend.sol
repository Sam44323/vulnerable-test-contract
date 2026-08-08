// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Market} from "./Market.sol";
import {MockERC20} from "../mocks/MockERC20.sol";

/// @notice Protocol hub: registers lending markets, holds global protocol
/// parameters, and centralizes owner controls + pause.
contract YieldLend {
    address public owner;
    address public feeRecipient;
    uint256 public protocolFee; // basis points, 1e4 == 100%
    bool public paused;

    Market[] public markets;
    mapping(address => bool) public isMarket;

    event MarketAdded(address indexed market, address indexed underlying);
    event ProtocolParamsSet(address feeRecipient, uint256 protocolFee);

    constructor() {
        owner = msg.sender;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "not owner");
        _;
    }

    modifier notPaused() {
        require(!paused, "paused");
        _;
    }

    function addMarket(MockERC20 underlying, Market market) external onlyOwner {
        markets.push(market);
        isMarket[address(market)] = true;
        emit MarketAdded(address(market), address(underlying));
    }

    function listMarkets() external view returns (Market[] memory) {
        return markets;
    }

    /// @dev Updates protocol fee routing.
    function setProtocolParams(address _feeRecipient, uint256 _protocolFee) external {
        require(_protocolFee <= 1e4, "fee too high");
        feeRecipient = _feeRecipient;
        protocolFee = _protocolFee;
        emit ProtocolParamsSet(_feeRecipient, _protocolFee);
    }

    /// @dev Correctly guarded owner-only pause control.
    function setPaused(bool _paused) external onlyOwner {
        paused = _paused;
    }

    /// @dev Routes accrued protocol fees to the fee recipient.
    function routeFee(Market market, uint256 amount) external notPaused {
        require(isMarket[address(market)], "unknown market");
        // (omitted) would sweep protocol fees to feeRecipient
    }
}

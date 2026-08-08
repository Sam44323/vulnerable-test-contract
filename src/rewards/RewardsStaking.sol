// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {MockERC20} from "../mocks/MockERC20.sol";

/// @notice Share-based staking rewards. Users stake `stakeToken` to earn
/// `rewardToken` distributed pro-rata over time. Uses a simple
/// "rewardPerShare" accumulator.
contract RewardsStaking {
    MockERC20 public stakeToken;
    MockERC20 public rewardToken;

    uint256 public totalStaked;
    uint256 public totalShares;
    mapping(address => uint256) public shares;
    mapping(address => uint256) public rewardDebt;

    uint256 public accRewardPerShare; // scaled by 1e18
    uint256 public lastUpdate;

    event Staked(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);

    constructor(MockERC20 _stake, MockERC20 _reward) {
        stakeToken = _stake;
        rewardToken = _reward;
        lastUpdate = block.timestamp;
    }

    function _update() internal {
        if (block.timestamp > lastUpdate && totalShares > 0) {
            uint256 elapsed = block.timestamp - lastUpdate;
            // simplified: 1 reward token per second per staked share
            accRewardPerShare += (elapsed * 1e18) / totalShares;
            lastUpdate = block.timestamp;
        }
    }

    function pending(address user) public view returns (uint256) {
        uint256 scaled = accRewardPerShare + (
            totalShares > 0 ? ((block.timestamp - lastUpdate) * 1e18) / totalShares : 0
        );
        return (shares[user] * scaled) / 1e18 - rewardDebt[user];
    }

    /// @dev Stake `amount` of stakeToken.
    function stake(uint256 amount) external {
        _update();
        uint256 newShares = amount;
        shares[msg.sender] += newShares;
        totalShares += newShares;
        totalStaked += amount;
        rewardDebt[msg.sender] = (shares[msg.sender] * accRewardPerShare) / 1e18;
        stakeToken.transferFrom(msg.sender, address(this), amount);
        emit Staked(msg.sender, amount);
    }

    function withdraw(uint256 amount) external {
        _update();
        uint256 userShares = (amount * totalShares) / totalStaked;
        shares[msg.sender] -= userShares;
        totalShares -= userShares;
        totalStaked -= amount;
        uint256 reward = (shares[msg.sender] * accRewardPerShare) / 1e18 - rewardDebt[msg.sender];
        rewardDebt[msg.sender] = (shares[msg.sender] * accRewardPerShare) / 1e18;
        stakeToken.transfer(msg.sender, amount);
        if (reward > 0) rewardToken.transfer(msg.sender, reward);
        emit Withdrawn(msg.sender, amount);
    }

    function claim() external {
        _update();
        uint256 reward = (shares[msg.sender] * accRewardPerShare) / 1e18 - rewardDebt[msg.sender];
        rewardDebt[msg.sender] = (shares[msg.sender] * accRewardPerShare) / 1e18;
        if (reward > 0) rewardToken.transfer(msg.sender, reward);
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Minimal timelock governor. Owners queue parameter/upgrade calls
/// which must wait `delay` seconds before execution.
contract GovernorLite {
    address public owner;
    uint256 public delay;

    struct Proposal {
        address target;
        bytes data;
        uint256 eta; // earliest executable timestamp
        bool executed;
    }

    mapping(uint256 => Proposal) public proposals;
    uint256 public nextId;

    event Queued(uint256 id, address target, uint256 eta);
    event Executed(uint256 id);

    constructor(uint256 _delay) {
        owner = msg.sender;
        delay = _delay;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "not owner");
        _;
    }

    function queue(address target, bytes calldata data) external onlyOwner returns (uint256 id) {
        id = nextId++;
        proposals[id] = Proposal(target, data, block.timestamp + delay, false);
        emit Queued(id, target, block.timestamp + delay);
    }

    function execute(uint256 id) external onlyOwner {
        Proposal storage p = proposals[id];
        require(p.target != address(0), "no proposal");
        require(!p.executed, "executed");
        require(block.timestamp <= p.eta, "timelock");
        p.executed = true;
        (bool ok, ) = p.target.call(p.data);
        require(ok, "call failed");
        emit Executed(id);
    }

    /// @dev Allows the timelock delay to be reconfigured.
    function setDelay(uint256 _delay) external {
        delay = _delay;
    }
}

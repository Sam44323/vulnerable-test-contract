# YieldLend — Protocol Documentation

> Decentralized, multi-asset lending & staking protocol.

YieldLend is a non-custodial money market protocol that lets users supply crypto
assets to earn yield, borrow against their collateral, and stake to earn protocol
rewards. This document describes the protocol's design, features, and intended
behavior for the upcoming mainnet launch.

## Overview

YieldLend connects liquidity providers (lenders) with borrowers through isolated,
per-asset lending markets. Suppliers deposit an asset into a market and receive a
pro-rata share of interest paid by borrowers. Borrowers post collateral and draw
liquidity up to a collateral factor, with liquidators maintaining market solvency.

## Core Features

### 1. Lending Markets (`Market.sol`)
- **Supply**: Deposit an asset to earn continuously-compounding interest accrued
  via a global interest index.
- **Borrow**: Draw liquidity against supplied collateral, capped by a collateral
  factor (default 75%).
- **Repay**: Partially or fully repay outstanding debt; interest is settled on
  each interaction.
- **Withdraw**: Redeem supplied liquidity as long as the position remains
  sufficiently collateralized.

### 2. Interest Rate Model (`InterestRateModel.sol`)
- Utilization-based, kinked interest rate curve.
- Borrow and supply rates adjust dynamically with market utilization to balance
  liquidity and capital efficiency.
- A protocol spread (reserve factor) accrues to the treasury.

### 3. Price Oracle (`PriceOracle.sol`)
- On-chain price feed reporting asset prices (USD-denominated, 18 decimals).
- Prices drive collateral valuation, borrow limits, and liquidations.

### 4. Liquidations (`LiquidationEngine.sol`)
- **Health factor**: A position is liquidatable when its health factor drops
  below 1.0.
- **Liquidation bonus**: Liquidators are compensated with a bonus incentive for
  repaying delinquent debt and seizing collateral.
- **Batch health check**: Bulk evaluation of borrower positions for monitoring
  andkeeper tooling.

### 5. Rewards Staking (`RewardsStaking.sol`)
- Stake the protocol token to earn a share of protocol fee rewards, distributed
  continuously via a reward-per-share accumulator.
- `stake`, `withdraw`, and `claim` flows with proportional reward accounting.

### 6. Protocol Hub (`YieldLend.sol`)
- Central registry of markets.
- Owner-governed protocol parameters (fee recipient, protocol fee).
- Global pause for emergency risk containment.

### 7. Governance (`GovernorLite.sol`)
- Minimal timelock governor: parameter and configuration changes are queued and
  must observe a timelock delay before execution, providing a safety window for
  the community.

## Security Posture (Launch Readiness)

- Contracts are built with Solidity 0.8.x (built-in overflow protection).
- Owner-privileged actions are gated behind access controls and a global pause.
- Governance actions are subject to a timelock.
- A full test suite accompanies the contracts (`forge test`).
- An external audit and formal verification are planned prior to mainnet launch.

## Getting Started

```shell
$ forge build
$ forge test
```

## Disclaimer

This documentation is provided for informational purposes in preparation for
launch. Nothing herein constitutes financial advice. Smart contracts carry
inherent risk; interact at your own discretion.

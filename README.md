# Vulnerable-Test Contracts

This is a **test repository** containing intentionally vulnerable smart contracts.

It serves as an **analyzer benchmark set** for the [audit-agent-workflow](https://github.com/anomalyco/opencode) — a collection of deliberately buggy Solidity contracts used to evaluate and exercise security analyzers/audit agents.

## Purpose

- Provide a curated set of contracts with known vulnerabilities / bugs.
- Act as a test fixture suite for running and validating audit/analysis agents.
- Measure detector coverage and reduce false negatives/positives in the audit workflow.

## Contents

- `src/` — vulnerable contracts under analysis.
- `test/` — test cases.
- `script/` — deployment scripts.

## Usage

Built with [Foundry](https://book.getfoundry.sh/).

```shell
$ forge build
$ forge test
```

## Disclaimer

These overall contracts are intentionally insecure. Do **not** deploy them to any live network or use them in production.

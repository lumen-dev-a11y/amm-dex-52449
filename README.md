# amm-dex-52449

A minimal CPMM AMM DEX demo using a **524.49-inspired dynamic fee strategy**.

## What this is

- `SimpleCPMMDex.sol`: constant-product AMM (x*y=k)
- `DynamicFeeStrategy52449.sol`: dynamic fee controller inspired by the 524.49 competition strategy
- Fee is hard-capped at **0.3% (30 bps)**

## Fee policy (<=0.3%)

- `baseFeeBps = 10` (0.10%)
- Dynamic add-ons from volatility / toxicity / directional pressure
- Final fee clamped to `[1, 30]` bps

## Why this cap

Your requirement is fee cannot exceed 0.3%, so this implementation enforces `MAX_FEE_BPS = 30`.

## Notes

This is a practical DEX scaffold, not a production-audited protocol. Add full tests, oracle protections, and access controls before production use.

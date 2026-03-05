// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract DynamicFeeStrategy52449 {
    uint256 public constant MAX_FEE_BPS = 30; // 0.30%
    uint256 public constant MIN_FEE_BPS = 1;  // 0.01%

    // 524.49-inspired lightweight signals
    uint256 public baseFeeBps = 10; // 0.10%
    uint256 public sigmaEma;        // volatility proxy
    uint256 public toxEma;          // toxicity proxy
    int256 public dirState;         // signed directional pressure

    uint256 private constant ALPHA_VOL = 20; // EMA weights /100
    uint256 private constant ALPHA_TOX = 15;

    function quoteFeeBps(bool isBuy, uint256 spotPriceX1e18, uint256 fairPriceX1e18, uint256 tradeRatioX1e18)
        external
        view
        returns (uint256 feeBps)
    {
        uint256 sigma = sigmaEma;
        uint256 tox = toxEma;

        uint256 volAdd = sigma / 2e16; // tune: ~0-10bps in normal regime
        uint256 toxAdd = tox / 2e16;
        uint256 sizeAdd = tradeRatioX1e18 / 2e17; // 20% ratio => +1bps

        uint256 dirAdd;
        if (isBuy && dirState > 0) dirAdd = uint256(dirState) / 5e16;
        if (!isBuy && dirState < 0) dirAdd = uint256(-dirState) / 5e16;

        uint256 priceDivergence = _absDiff(spotPriceX1e18, fairPriceX1e18);
        uint256 staleAdd = fairPriceX1e18 > 0 ? (priceDivergence * 10) / fairPriceX1e18 : 0;

        feeBps = baseFeeBps + volAdd + toxAdd + sizeAdd + dirAdd + staleAdd;
        if (feeBps > MAX_FEE_BPS) feeBps = MAX_FEE_BPS;
        if (feeBps < MIN_FEE_BPS) feeBps = MIN_FEE_BPS;
    }

    function updateAfterTrade(
        bool isBuy,
        uint256 spotPriceX1e18,
        uint256 fairPriceX1e18,
        uint256 tradeRatioX1e18
    ) external {
        uint256 ret = fairPriceX1e18 > 0 ? (_absDiff(spotPriceX1e18, fairPriceX1e18) * 1e18) / fairPriceX1e18 : 0;
        sigmaEma = (sigmaEma * (100 - ALPHA_VOL) + ret * ALPHA_VOL) / 100;

        uint256 tox = ret; // simplified toxicity proxy
        toxEma = (toxEma * (100 - ALPHA_TOX) + tox * ALPHA_TOX) / 100;

        int256 push = int256(tradeRatioX1e18 / 5);
        if (isBuy) dirState += push;
        else dirState -= push;

        // soft decay
        dirState = (dirState * 95) / 100;
    }

    function _absDiff(uint256 a, uint256 b) private pure returns (uint256) {
        return a >= b ? a - b : b - a;
    }
}

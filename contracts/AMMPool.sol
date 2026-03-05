// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20Minimal {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
}

interface IFeeStrategyV1 {
    function quoteFeeBps(bool isBuy, uint256 spotPriceX1e18, uint256 fairPriceX1e18, uint256 tradeRatioX1e18)
        external
        view
        returns (uint256);
    function updateAfterTrade(bool isBuy, uint256 spotPriceX1e18, uint256 fairPriceX1e18, uint256 tradeRatioX1e18)
        external;
}

contract AMMPool {
    address public immutable token0;
    address public immutable token1;
    address public immutable strategy;

    uint256 public reserve0;
    uint256 public reserve1;
    uint256 public totalShares;
    mapping(address => uint256) public shares;

    constructor(address _token0, address _token1, address _strategy) {
        token0 = _token0;
        token1 = _token1;
        strategy = _strategy;
    }

    function addLiquidity(uint256 amount0, uint256 amount1, address to) external returns (uint256 minted) {
        require(amount0 > 0 && amount1 > 0, "bad amounts");
        IERC20Minimal(token0).transferFrom(msg.sender, address(this), amount0);
        IERC20Minimal(token1).transferFrom(msg.sender, address(this), amount1);

        if (totalShares == 0) {
            minted = _sqrt(amount0 * amount1);
        } else {
            uint256 s0 = (amount0 * totalShares) / reserve0;
            uint256 s1 = (amount1 * totalShares) / reserve1;
            minted = s0 < s1 ? s0 : s1;
        }
        require(minted > 0, "zero share");

        reserve0 += amount0;
        reserve1 += amount1;
        totalShares += minted;
        shares[to] += minted;
    }

    function removeLiquidity(uint256 share, address to) external returns (uint256 amount0, uint256 amount1) {
        require(share > 0 && shares[msg.sender] >= share, "bad share");
        amount0 = (reserve0 * share) / totalShares;
        amount1 = (reserve1 * share) / totalShares;

        shares[msg.sender] -= share;
        totalShares -= share;
        reserve0 -= amount0;
        reserve1 -= amount1;

        IERC20Minimal(token0).transfer(to, amount0);
        IERC20Minimal(token1).transfer(to, amount1);
    }

    // tokenIn must be token0 or token1
    function swapExactIn(address tokenIn, uint256 amountIn, address to) external returns (uint256 amountOut) {
        require(amountIn > 0, "amountIn=0");
        bool zeroIn = tokenIn == token0;
        require(zeroIn || tokenIn == token1, "invalid tokenIn");

        bool isBuyToken0 = !zeroIn; // token1->token0 is buy token0
        uint256 spot = reserve0 > 0 ? (reserve1 * 1e18) / reserve0 : 0;
        uint256 fair = spot; // replace with oracle/TWAP for production
        uint256 tradeRatio = zeroIn
            ? (reserve0 > 0 ? (amountIn * 1e18) / reserve0 : 0)
            : (reserve1 > 0 ? (amountIn * 1e18) / reserve1 : 0);

        uint256 feeBps = IFeeStrategyV1(strategy).quoteFeeBps(isBuyToken0, spot, fair, tradeRatio);
        uint256 inAfterFee = (amountIn * (10000 - feeBps)) / 10000;

        if (zeroIn) {
            IERC20Minimal(token0).transferFrom(msg.sender, address(this), amountIn);
            uint256 k = reserve0 * reserve1;
            uint256 newR0 = reserve0 + inAfterFee;
            uint256 newR1 = k / newR0;
            amountOut = reserve1 - newR1;
            reserve0 = newR0;
            reserve1 = newR1;
            IERC20Minimal(token1).transfer(to, amountOut);
        } else {
            IERC20Minimal(token1).transferFrom(msg.sender, address(this), amountIn);
            uint256 k = reserve0 * reserve1;
            uint256 newR1 = reserve1 + inAfterFee;
            uint256 newR0 = k / newR1;
            amountOut = reserve0 - newR0;
            reserve0 = newR0;
            reserve1 = newR1;
            IERC20Minimal(token0).transfer(to, amountOut);
        }

        IFeeStrategyV1(strategy).updateAfterTrade(isBuyToken0, spot, fair, tradeRatio);
    }

    function _sqrt(uint256 x) private pure returns (uint256 y) {
        if (x == 0) return 0;
        uint256 z = (x + 1) / 2;
        y = x;
        while (z < y) {
            y = z;
            z = (x / z + z) / 2;
        }
    }
}

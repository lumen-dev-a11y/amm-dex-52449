// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
}

interface IFeeStrategy {
    function quoteFeeBps(bool isBuy, uint256 spotPriceX1e18, uint256 fairPriceX1e18, uint256 tradeRatioX1e18)
        external
        view
        returns (uint256);
    function updateAfterTrade(bool isBuy, uint256 spotPriceX1e18, uint256 fairPriceX1e18, uint256 tradeRatioX1e18)
        external;
}

contract SimpleCPMMDex {
    IERC20 public immutable tokenX;
    IERC20 public immutable tokenY;
    IFeeStrategy public immutable strategy;

    uint256 public reserveX;
    uint256 public reserveY;

    constructor(address _x, address _y, address _strategy, uint256 x0, uint256 y0) {
        tokenX = IERC20(_x);
        tokenY = IERC20(_y);
        strategy = IFeeStrategy(_strategy);
        reserveX = x0;
        reserveY = y0;
    }

    // isBuy=true means trader pays Y, receives X (buy X)
    function swap(bool isBuy, uint256 amountIn) external returns (uint256 amountOut) {
        require(amountIn > 0, "amountIn=0");
        uint256 spot = reserveX > 0 ? (reserveY * 1e18) / reserveX : 0;
        uint256 fair = spot; // replace with oracle/TWAP in production

        uint256 tradeRatio = isBuy
            ? (reserveY > 0 ? (amountIn * 1e18) / reserveY : 0)
            : (reserveX > 0 ? (amountIn * 1e18) / reserveX : 0);

        uint256 feeBps = strategy.quoteFeeBps(isBuy, spot, fair, tradeRatio);
        uint256 amountInAfterFee = (amountIn * (10000 - feeBps)) / 10000;

        if (isBuy) {
            // y in, x out
            require(tokenY.transferFrom(msg.sender, address(this), amountIn), "transfer in Y failed");
            uint256 k = reserveX * reserveY;
            uint256 newReserveY = reserveY + amountInAfterFee;
            uint256 newReserveX = k / newReserveY;
            amountOut = reserveX - newReserveX;
            reserveX = newReserveX;
            reserveY = newReserveY;
            require(tokenX.transfer(msg.sender, amountOut), "transfer out X failed");
        } else {
            // x in, y out
            require(tokenX.transferFrom(msg.sender, address(this), amountIn), "transfer in X failed");
            uint256 k = reserveX * reserveY;
            uint256 newReserveX = reserveX + amountInAfterFee;
            uint256 newReserveY = k / newReserveX;
            amountOut = reserveY - newReserveY;
            reserveX = newReserveX;
            reserveY = newReserveY;
            require(tokenY.transfer(msg.sender, amountOut), "transfer out Y failed");
        }

        strategy.updateAfterTrade(isBuy, spot, fair, tradeRatio);
    }
}

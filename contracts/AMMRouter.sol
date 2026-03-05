// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IAMMFactory {
    function getPool(address tokenA, address tokenB) external view returns (address);
}

interface IAMMPool {
    function addLiquidity(uint256 amount0, uint256 amount1, address to) external returns (uint256 minted);
    function removeLiquidity(uint256 share, address to) external returns (uint256 amount0, uint256 amount1);
    function swapExactIn(address tokenIn, uint256 amountIn, address to) external returns (uint256 amountOut);
    function token0() external view returns (address);
}

contract AMMRouter {
    IAMMFactory public immutable factory;

    constructor(address _factory) {
        factory = IAMMFactory(_factory);
    }

    function addLiquidity(address tokenA, address tokenB, uint256 amtA, uint256 amtB, address to)
        external
        returns (uint256 minted)
    {
        address pool = factory.getPool(tokenA, tokenB);
        require(pool != address(0), "pool not found");

        // Pool expects token0/token1 order
        if (IAMMPool(pool).token0() == tokenA) {
            minted = IAMMPool(pool).addLiquidity(amtA, amtB, to);
        } else {
            minted = IAMMPool(pool).addLiquidity(amtB, amtA, to);
        }
    }

    function removeLiquidity(address tokenA, address tokenB, uint256 share, address to)
        external
        returns (uint256 amountA, uint256 amountB)
    {
        address pool = factory.getPool(tokenA, tokenB);
        require(pool != address(0), "pool not found");
        (uint256 out0, uint256 out1) = IAMMPool(pool).removeLiquidity(share, to);
        if (IAMMPool(pool).token0() == tokenA) {
            amountA = out0;
            amountB = out1;
        } else {
            amountA = out1;
            amountB = out0;
        }
    }

    function swapExactIn(address tokenIn, address tokenOut, uint256 amountIn, address to)
        external
        returns (uint256 amountOut)
    {
        address pool = factory.getPool(tokenIn, tokenOut);
        require(pool != address(0), "pool not found");
        amountOut = IAMMPool(pool).swapExactIn(tokenIn, amountIn, to);
    }
}

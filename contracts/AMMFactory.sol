// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./AMMPool.sol";

contract AMMFactory {
    mapping(address => mapping(address => address)) public getPool;
    address[] public allPools;

    event PoolCreated(address indexed token0, address indexed token1, address pool, address strategy);

    function createPool(address tokenA, address tokenB, address strategy) external returns (address pool) {
        require(tokenA != tokenB, "same token");
        (address token0, address token1) = tokenA < tokenB ? (tokenA, tokenB) : (tokenB, tokenA);
        require(token0 != address(0), "zero address");
        require(getPool[token0][token1] == address(0), "pool exists");

        pool = address(new AMMPool(token0, token1, strategy));
        getPool[token0][token1] = pool;
        getPool[token1][token0] = pool;
        allPools.push(pool);

        emit PoolCreated(token0, token1, pool, strategy);
    }

    function allPoolsLength() external view returns (uint256) {
        return allPools.length;
    }
}

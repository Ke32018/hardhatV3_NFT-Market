// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@chainlink/contracts/src/v0.8/interfaces/AggregatorV3Interface.sol";

contract MockAggregatorV3 is AggregatorV3Interface {
    uint256 private price;
    uint8 private decimals_;
    
    constructor(uint256 _price, uint8 _decimals) {
        price = _price;
        decimals_ = _decimals;
    }
    
    function latestRoundData()
        external
        view
        override
        returns (
            uint80 roundId,
            int256 answer,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        )
    {
        return (1, int256(price), block.timestamp, block.timestamp, 1);
    }
    
    function getRoundData(uint80 _roundId)
        external
        view
        override
        returns (
            uint80 roundId,
            int256 answer,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        )
    {
        return (_roundId, int256(price), block.timestamp, block.timestamp, 1);
    }
    
    function decimals() external view override returns (uint8) {
        return decimals_;
    }
    
    function description() external view override returns (string memory) {
        return "Mock Price Feed";
    }
    
    function version() external view override returns (uint256) {
        return 1;
    }
    
    function setPrice(uint256 _price) external {
        price = _price;
    }
}

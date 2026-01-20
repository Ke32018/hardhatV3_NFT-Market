// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/interfaces/AggregatorV3Interface.sol";

contract NFTAuctionV2 is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    uint8 private constant USD_DECIMALS = 8;
    
    address public admin;
    AggregatorV3Interface public ethPriceFeed;
    AggregatorV3Interface public usdcPriceFeed;
    
    struct Auction {
        bool end;
        IERC721 nft;
        uint256 nftId;
        address payable seller;
        uint256 startingTime;
        address highestBidder;
        uint256 startingPriceInDollar;
        uint256 duration;
        IERC20 paymentToken;
        uint256 highestBid;
    }
    
    mapping(uint256 => mapping(address => uint256)) public bids;
    mapping(uint256 => mapping(address => uint256)) public bidMethods;
    uint256 public auctionId;
    mapping(uint256 => Auction) public auctions;
    
    uint256 public minDuration;

    event StartBid(uint256 auctionId, address nft, uint256 nftId, uint256 startingPriceInDollar);
    event Bid(address indexed sender, uint256 auctionId, uint256 amount, uint256 bidMethod, uint256 bidInDollar);
    event Withdraw(address indexed bidder, uint256 auctionId, uint256 amount);
    event EndBid(uint256 indexed auctionId);

    function initialize(address admin_, uint256 minDuration_) external initializer {
        __Ownable_init(msg.sender);
        require(admin_ != address(0), "invalid admin");
        admin = admin_;
        minDuration = minDuration_ > 60 ? minDuration_ : 60;
        
        ethPriceFeed = AggregatorV3Interface(0x694AA1769357215DE4FAC081bf1f309aDC325306);
        usdcPriceFeed = AggregatorV3Interface(0xA2F78ab2355fe2f984D808B5CeE7FD0A93D5270E);
    }
    
    function setPriceFeeds(address ethFeed, address usdcFeed) external onlyOwner {
        require(ethFeed != address(0), "invalid eth feed");
        require(usdcFeed != address(0), "invalid usdc feed");
        ethPriceFeed = AggregatorV3Interface(ethFeed);
        usdcPriceFeed = AggregatorV3Interface(usdcFeed);
    }

    function setMinDuration(uint256 newMinDuration) external onlyOwner {
        require(newMinDuration >= 60, "duration too short");
        minDuration = newMinDuration;
    }

    function start(
        address seller,
        uint256 nftId,
        address nft,
        uint256 startingPriceInDollar,
        uint256 duration,
        address paymentToken
    ) external onlyOwner {
        require(nft != address(0), "invalid nft");
        require(duration >= minDuration, "invalid duration");
        require(paymentToken != address(0), "invalid payment token");
        auctions[auctionId] = Auction({
            end: false,
            nft: IERC721(nft),
            nftId: nftId,
            seller: payable(seller),
            startingTime: block.timestamp,
            startingPriceInDollar: startingPriceInDollar,
            duration: duration,
            paymentToken: IERC20(paymentToken),
            highestBid: 0,
            highestBidder: address(0)
        });
        emit StartBid(auctionId, nft, nftId, startingPriceInDollar);
        auctionId++;
    }

    function bid(uint256 auctionId_) external payable {
        Auction storage auction = auctions[auctionId_];
        uint256 allowance = auction.paymentToken.allowance(msg.sender, address(this));
        require(msg.value > 0 || allowance > 0, "invalid bid");
        require((msg.value > 0) != (allowance > 0), "only one of ETH or token");
        require(auction.startingTime > 0, "not started");
        require(!auction.end, "ended");
        require(block.timestamp < auction.startingTime + auction.duration, "ended");
        
        if (auction.highestBidder != address(0)) {
            bids[auctionId_][auction.highestBidder] += auction.highestBid;
        }
        
        uint256 bidMethod;
        uint256 bidPrice;
        
        if (msg.value > 0) {
            bidMethod = bidMethods[auctionId_][msg.sender];
            if (bidMethod == 0) {
                bidMethod = 1;
                bidMethods[auctionId_][msg.sender] = bidMethod;
            } else {
                require(bidMethod == 1, "invalid method");
            }
            uint256 price = getPriceInDollar(bidMethod);
            uint8 priceDecimals = getPriceDecimals(bidMethod);
            bidPrice = _toUsd(msg.value, 18, price, priceDecimals);
            auction.highestBid = msg.value;
        } else {
            require(allowance > 0, "invalid payment");
            bidMethod = bidMethods[auctionId_][msg.sender];
            if (bidMethod == 0) {
                bidMethod = 2;
                bidMethods[auctionId_][msg.sender] = bidMethod;
            } else {
                require(bidMethod == 2, "invalid method");
            }
            uint256 price = getPriceInDollar(bidMethod);
            uint8 priceDecimals = getPriceDecimals(bidMethod);
            uint8 tokenDecimals = IERC20Metadata(address(auction.paymentToken)).decimals();
            bidPrice = _toUsd(allowance, tokenDecimals, price, priceDecimals);
            auction.highestBid = allowance;
            auction.paymentToken.transferFrom(msg.sender, address(this), allowance);
        }
        
        require(auction.startingPriceInDollar < bidPrice, "invalid startingPrice");
        auction.highestBidder = msg.sender;
        emit Bid(msg.sender, auctionId_, auction.highestBid, bidMethod, bidPrice);
    }

    function withdraw(uint256 auctionId_) external {
        Auction storage auction = auctions[auctionId_];
        require(block.timestamp >= auction.startingTime + auction.duration, "not ended");
        uint256 bidMethod = bidMethods[auctionId_][msg.sender];
        uint256 bal = bids[auctionId_][msg.sender];
        bids[auctionId_][msg.sender] = 0;
        
        if (bidMethod == 1) {
            payable(msg.sender).transfer(bal);
        } else {
            auction.paymentToken.transfer(msg.sender, bal);
        }
        emit Withdraw(msg.sender, auctionId_, bal);
    }

    function endBidding(uint256 auctionId_) external {
        Auction storage auction = auctions[auctionId_];
        require(!auction.end, "ended");
        auction.end = true;
        if (auction.highestBidder != address(0)) {
            auction.nft.transferFrom(auction.seller, auction.highestBidder, auction.nftId);
            if (auction.highestBid > 0) {
                if (bidMethods[auctionId_][auction.highestBidder] == 1) {
                    payable(auction.seller).transfer(auction.highestBid);
                } else {
                    auction.paymentToken.transfer(auction.seller, auction.highestBid);
                }
            }
        } else {
            auction.nft.transferFrom(auction.seller, auction.seller, auction.nftId);
        }
        emit EndBid(auctionId_);
    }

    function getPriceInDollar(uint256 bidMethod) public view returns (uint256) {
        AggregatorV3Interface dataFeed;
        if (bidMethod == 1) {
            dataFeed = ethPriceFeed;
        } else {
            dataFeed = usdcPriceFeed;
        }
        (, int256 answer, , , ) = dataFeed.latestRoundData();
        return uint256(answer);
    }

    function getPriceDecimals(uint256 bidMethod) public view returns (uint8) {
        AggregatorV3Interface dataFeed;
        if (bidMethod == 1) {
            dataFeed = ethPriceFeed;
        } else {
            dataFeed = usdcPriceFeed;
        }
        return dataFeed.decimals();
    }

    function _toUsd(uint256 amount, uint8 amountDecimals, uint256 price, uint8 priceDecimals)
        internal
        pure
        returns (uint256)
    {
        uint256 scale = 10 ** uint256(amountDecimals);
        uint256 usd = (amount * price) / scale;
        if (priceDecimals > USD_DECIMALS) {
            usd /= 10 ** uint256(priceDecimals - USD_DECIMALS);
        } else if (priceDecimals < USD_DECIMALS) {
            usd *= 10 ** uint256(USD_DECIMALS - priceDecimals);
        }
        return usd;
    }
    
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
    
    function getVersion() external pure returns (string memory) {
        return "NFTAuctionV2";
    }
}
import assert from "node:assert/strict";
import { describe, it } from "node:test";

import { network } from "hardhat";
import { parseUnits, parseEther } from "viem";

describe("NFTAuction", async function () {
  const { viem } = await network.connect();
  
  let nft: any;
  let auction: any;
  let mockToken: any;
  let ethPriceFeed: any;
  let usdcPriceFeed: any;
  let owner: any;
  let seller: any;
  let bidder1: any;
  let bidder2: any;

  it("Should deploy all contracts", async function () {
    const accounts = await viem.getWalletClients();
    owner = accounts[0];
    seller = accounts[1];
    bidder1 = accounts[2];
    bidder2 = accounts[3];
    
    nft = await viem.deployContract("AuctionNFT");
    mockToken = await viem.deployContract("MockERC20");
    
    ethPriceFeed = await viem.deployContract("MockAggregatorV3", [300000000000n, 8n]);
    usdcPriceFeed = await viem.deployContract("MockAggregatorV3", [100000000n, 8n]);
    
    auction = await viem.deployContract("NFTAuction");
    
    assert.ok(nft.address);
    assert.ok(auction.address);
    assert.ok(mockToken.address);
    assert.ok(ethPriceFeed.address);
    assert.ok(usdcPriceFeed.address);
  });

  it("Should initialize auction contract", async function () {
    const hash = await auction.write.initialize([owner.account.address], { account: owner.account });
    
    const admin = await auction.read.admin();
    assert.equal(admin.toLowerCase(), owner.account.address.toLowerCase());
  });

  it("Should set price feeds for testing", async function () {
    const hash = await auction.write.setPriceFeeds([ethPriceFeed.address, usdcPriceFeed.address], { account: owner.account });
    
    const ethFeed = await auction.read.ethPriceFeed();
    const usdcFeed = await auction.read.usdcPriceFeed();
    assert.equal(ethFeed.toLowerCase(), ethPriceFeed.address.toLowerCase());
    assert.equal(usdcFeed.toLowerCase(), usdcPriceFeed.address.toLowerCase());
  });

  it("Should mint NFT", async function () {
    const hash = await nft.write.safeMint([seller.account.address, "ipfs://test"], { account: owner.account });
    
    const ownerOf = await nft.read.ownerOf([0n]);
    assert.equal(ownerOf.toLowerCase(), seller.account.address.toLowerCase());
  });

  it("Should mint mock tokens to bidders", async function () {
    await mockToken.write.mint([bidder1.account.address, parseEther("5000")], { account: owner.account });
    await mockToken.write.mint([bidder2.account.address, parseEther("5000")], { account: owner.account });
    
    const balance1 = await mockToken.read.balanceOf([bidder1.account.address]);
    const balance2 = await mockToken.read.balanceOf([bidder2.account.address]);
    
    assert.equal(balance1, parseEther("5000"));
    assert.equal(balance2, parseEther("5000"));
  });

  it("Should start an auction", async function () {
    await nft.write.approve([auction.address, 0n], { account: seller.account });
    
    const hash = await auction.write.start([
      seller.account.address, 
      0n, 
      nft.address, 
      parseUnits("1000", 8), 
      60n, 
      mockToken.address
    ], { account: owner.account });
    
    const auctionData = await auction.read.auctions([0n]);
    assert.ok(auctionData);
  });

  it("Should bid with ETH", async function () {
    const hash = await auction.write.bid([0n], { 
      account: bidder1.account, 
      value: parseEther("1") 
    });
    
    const auctionData = await auction.read.auctions([0n]);
    assert.ok(auctionData);
  });

  it("Should bid with higher ETH", async function () {
    const hash = await auction.write.bid([0n], { 
      account: bidder2.account, 
      value: parseEther("2") 
    });
    
    const auctionData = await auction.read.auctions([0n]);
    assert.ok(auctionData);
    
    const bidAmount = await auction.read.bids([0n, bidder1.account.address]);
    assert.equal(bidAmount, parseEther("1"));
  });

  it("Should end auction and transfer NFT to winner", async function () {
    const hash = await auction.write.endBidding([0n], { account: owner.account });
    
    const ownerOf = await nft.read.ownerOf([0n]);
    assert.equal(ownerOf.toLowerCase(), bidder2.account.address.toLowerCase());
  });

  it("Should return correct version", async function () {
    const version = await auction.read.getVersion();
    assert.equal(version, "NFTAuctionV1");
  });

  it("Should bid with ERC20 token", async function () {
    await nft.write.safeMint([seller.account.address, "ipfs://test2"], { account: owner.account });
    await nft.write.approve([auction.address, 1n], { account: seller.account });
    
    await auction.write.start([
      seller.account.address, 
      1n, 
      nft.address, 
      parseUnits("1000", 8), 
      60n, 
      mockToken.address
    ], { account: owner.account });
    
    await mockToken.write.approve([auction.address, parseEther("2000")], { account: bidder1.account });
    
    const hash = await auction.write.bid([1n], { account: bidder1.account });
    
    const auctionData = await auction.read.auctions([1n]);
    assert.ok(auctionData);
  });
});

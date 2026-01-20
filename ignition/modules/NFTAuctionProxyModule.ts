import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

export default buildModule("NFTAuctionProxyModule", (m) => {
  const auctionImpl = m.contract("NFTAuction");
  
  const admin = m.getAccount(0);
  
  const initData = m.encodeFunctionCall(auctionImpl, "initialize", [admin]);
  
  const proxy = m.contract("ERC1967Proxy", [auctionImpl, initData]);
  
  const auction = m.contractAt("NFTAuction", proxy);

  return { auction, proxy };
});

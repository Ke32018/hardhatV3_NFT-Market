import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

export default buildModule("NFTAuctionUpgradeModule", (m) => {
  const auctionV2 = m.contract("NFTAuctionV2");
  
  const proxyAddress = m.getParameter("proxyAddress");
  
  const proxy = m.contractAt("ERC1967Proxy", proxyAddress);
  
  const admin = m.getAccount(0);
  
  m.call(proxy, "upgradeTo", [auctionV2], { from: admin });

  return { auctionV2, proxy };
});

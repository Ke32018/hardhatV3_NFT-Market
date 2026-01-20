import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

export default buildModule("AuctionNFTModule", (m) => {
  const nft = m.contract("AuctionNFT");

  return { nft };
});

# NFT 拍卖市场

### :white_check_mark: 项目介绍

本项目使用 Hardhat v3 框架开发了一个 NFT 拍卖市场，实现了以下功能：

1. **NFT 合约** - 基于 ERC721 标准的 NFT 合约，支持铸造和转移
2. **拍卖合约** - 支持 NFT 拍卖、ETH/ERC20 出价、自动结算
3. **Chainlink 预言机** - 集成 Chainlink Price Feed，将 ETH 和 ERC20 代币价格转换为美元
4. **UUPS 代理升级** - 使用 UUPS 模式实现合约可升级性

---

## 项目结构

```
hardhatV3_NFT-Market/
├── contracts/
│   ├── AuctionNFT.sol           # NFT 合约（ERC721）
│   ├── NFTAuction.sol           # 拍卖合约 V1
│   ├── NFTAuctionV2.sol         # 拍卖合约 V2（升级版）
│   └── MockERC20.sol            # 模拟 ERC20 代币合约（测试用）
├── ignition/modules/
│   ├── AuctionNFT.ts            # NFT 合约部署模块
│   ├── NFTAuctionProxyModule.ts # 拍卖合约代理部署模块
│   ├── NFTAuctionUpgradeModule.ts # 拍卖合约升级部署模块
│   └── MockERC20.ts             # MockERC20 部署模块
├── test/
│   └── NFTAuction.test.ts       # 测试用例
├── scripts/                     # 部署脚本
├── hardhat.config.ts            # Hardhat 配置
└── package.json                 # 项目依赖
```

---

## 功能说明

### AuctionNFT 合约

- **name**: "AuctionNFT"
- **symbol**: "ANFT"
- **功能**:
  - `safeMint(to, uri)` - 铸造 NFT
  - `totalSupply()` - 查询总供应量
  - 继承自 `ERC721URIStorage`，支持自定义 tokenURI

### NFTAuction 合约 (V1)

主要功能：

1. **初始化**
   - `initialize(admin_)` - 初始化合约，设置管理员

2. **启动拍卖**
   - `start(seller, nftId, nft, startingPriceInDollar, duration, paymentToken)`
   - 由管理员调用，启动一个 NFT 拍卖
   - `startingPriceInDollar` 单位为 8 位小数的 USD
   - `duration` 单位为秒，最小 30 秒

3. **出价**
   - `bid(auctionId)` - 参与拍卖
   - 支持使用 ETH 或 ERC20 代币出价
   - 使用 Chainlink Price Feed 将出价转换为美元进行比较
   - 出价必须高于当前最高出价和起拍价
   - 每个用户只能选择一种出价方式（ETH 或 Token）

4. **提款**
   - `withdraw(auctionId)` - 提取被超越的出价
   - 拍卖结束后，非最高出价者可以提取自己的出价

5. **结束拍卖**
   - `endBidding(auctionId)` - 由管理员调用结束拍卖
   - 将 NFT 转移给最高出价者
   - 将最高出价转移给卖家

### Chainlink 预言机集成

合约集成了 Chainlink Price Feed，支持以下价格源：

- **ETH/USD**: `0x694AA1769357215DE4FAC081bf1f309aDC325306` (Sepolia)
- **USDC/USD**: `0xA2F78ab2355fe2f984D808B5CeE7FD0A93D5270E` (Sepolia)

价格查询函数：`getPriceInDollar(bidMethod)`
- `bidMethod = 1`: ETH/USD
- `bidMethod = 2`: USDC/USD

### UUPS 代理升级

- **V1 → V2 升级内容**:
  - 添加 `minDuration` 参数，控制拍卖最小持续时间
  - 添加 `setMinDuration(newMinDuration)` 函数，允许管理员修改最小持续时间
  - 改进价格计算，支持不同精度的 Price Feed
  - V2 版本最小持续时间从 30 秒增加到 60 秒

- **升级函数**:
  - `upgradeTo(newImplementation)` - 升级代理的实现合约
  - `_authorizeUpgrade(address)` - 升级权限控制（仅 owner 可调用）

---

## 安装依赖

```bash
npm install
```

主要依赖：
- `@openzeppelin/contracts@^5.4.0` - OpenZeppelin 合约库
- `@openzeppelin/contracts-upgradeable@^5.4.0` - 可升级合约
- `@chainlink/contracts@^0.8.0` - Chainlink 合约
- `hardhat` ^3.1.5 - Hardhat 框架
- `@nomicfoundation/hardhat-toolbox-viem` - Hardhat 工具箱
- `@nomicfoundation/hardhat-ignition` - Hardhat Ignition 部署工具

---

## 测试

运行测试：

```bash
npx hardhat test
```

测试覆盖内容：
- NFT 铸造和转移
- 拍卖启动、出价、提款、结束
- ETH 和 ERC20 代币出价
- 合约升级功能

---

## 部署

### 本地部署

```bash
npx hardhat ignition deploy ignition/modules/AuctionNFT.ts --network hardhat
npx hardhat ignition deploy ignition/modules/NFTAuctionProxyModule.ts --network hardhat
```

### Sepolia 测试网部署

1. 配置环境变量：

创建 `.env` 文件或在 Hardhat 配置中设置：
```bash
SEPOLIA_RPC_URL=https://sepolia.infura.io/v3/YOUR_INFURA_KEY
SEPOLIA_PRIVATE_KEY=YOUR_PRIVATE_KEY
SEPOLIA_ETHERSCAN_API_KEY=YOUR_ETHERSCAN_API_KEY
```

2. 部署合约：

```bash
# 部署 NFT 合约
npx hardhat ignition deploy ignition/modules/AuctionNFT.ts --network sepolia --verify

# 部署拍卖合约（带代理）
npx hardhat ignition deploy ignition/modules/NFTAuctionProxyModule.ts --network sepolia --verify
```

3. 升级合约：

```bash
npx hardhat ignition deploy ignition/modules/NFTAuctionUpgradeModule.ts --network sepolia --verify \
  --parameters proxyAddress=YOUR_PROXY_ADDRESS
```

---

## 使用示例

### 1. 铸造 NFT

```javascript
const nft = await ethers.getContractAt("AuctionNFT", nftAddress);
await nft.safeMint(sellerAddress, "ipfs://QmXxx...xxx");
```

### 2. 启动拍卖

```javascript
const auction = await ethers.getContractAt("NFTAuction", proxyAddress);
await auction.start(
  sellerAddress,
  tokenId,
  nftAddress,
  ethers.parseUnits("100", 8), // $100 USD
  3600, // 1 hour
  tokenAddress
);
```

### 3. 使用 ETH 出价

```javascript
await auction.bid(auctionId, { value: ethers.parseEther("1") });
```

### 4. 使用 ERC20 出价

```javascript
const token = await ethers.getContractAt("MockERC20", tokenAddress);
await token.approve(auctionAddress, ethers.parseEther("100"));
await auction.bid(auctionId);
```

### 5. 结束拍卖

```javascript
await auction.endBidding(auctionId);
```

---

## Chainlink 预言机说明

### Sepolia 预言机地址

| 代币对 | 合约地址 |
|--------|----------|
| ETH/USD | 0x694AA1769357215DE4FAC081bf1f309aDC325306 |
| USDC/USD | 0xA2F78ab2355fe2f984D808B5CeE7FD0A93D5270E |

### 价格精度

- ETH/USD: 8 位小数
- USDC/USD: 8 位小数

### 其他网络

部署到其他网络时，请使用对应的 Chainlink Price Feed 地址。更多信息请访问 [Chainlink Data Feeds](https://docs.chain.link/data-feeds/price-feeds/addresses)。

---

## 合约升级流程

1. **部署 V2 实现合约**:
   ```bash
   npx hardhat ignition deploy ignition/modules/NFTAuctionUpgradeModule.ts --network sepolia --verify \
     --parameters proxyAddress=YOUR_PROXY_ADDRESS
   ```

2. **验证升级**:
   ```javascript
   const auction = await ethers.getContractAt("NFTAuctionV2", proxyAddress);
   const version = await auction.getVersion(); // 应返回 "NFTAuctionV2"
   ```

---

## 注意事项

1. **安全**: 
   - 生产环境使用前请进行充分的安全审计
   - 管理员私钥需妥善保管
   - 使用 Chainlink 预言机时注意价格数据的有效性

2. **Gas 优化**:
   - 批量操作时注意 gas 费用
   - 选择合适的交易时机以节省费用

3. **测试网使用**:
   - 需要有测试网 ETH 和测试代币
   - Sepolia 水龙头: https://sepoliafaucet.com/

---

## 参考

- [Hardhat 文档](https://hardhat.org/docs)
- [OpenZeppelin 文档](https://docs.openzeppelin.com/)
- [Chainlink 文档](https://docs.chain.link/)
- [UUPS 代理模式](https://docs.openzeppelin.com/contracts/upgrades/plugins/1.x)
- [Hardhat Ignition 文档](https://hardhat.org/ignition)

---

## 许可证

MIT License

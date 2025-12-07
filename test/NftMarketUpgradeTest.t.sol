// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import {Upgrades} from "openzeppelin-foundry-upgrades/Upgrades.sol";

import {MyNFT} from "../src/MyNFT.sol";
import {NftMarketV1} from "../src/NftMarketV1.sol";
import {NftMarketV2} from "../src/NftMarketV2.sol";

contract NftMarketUpgradeTest is Test {
    MyNFT public nft;
    NftMarketV1 public marketV1;
    NftMarketV2 public marketV2;

    address public nftProxy;
    address public marketProxy;

    uint256 internal sellerPk = 0xA11CE;
    uint256 internal buyerPk  = 0xB0B;
    address internal seller;
    address internal buyer;

    function setUp() public {
        seller = vm.addr(sellerPk);
        buyer  = vm.addr(buyerPk);

        vm.deal(seller, 100 ether);
        vm.deal(buyer, 100 ether);

        // 1. 本地通过 transparent proxy 部署 NFT
        nftProxy = Upgrades.deployTransparentProxy(
            "MyNFT.sol",
            address(this), // ProxyAdmin owner = 测试合约
            abi.encodeCall(MyNFT.initialize, ("MyNFT", "MNFT"))
        );

        // 2. 部署 MarketV1（proxy）
        marketProxy = Upgrades.deployTransparentProxy(
            "NftMarketV1.sol",
            address(this),
            abi.encodeCall(NftMarketV1.initialize, (nftProxy))
        );

        // 用 proxy 地址实例化合约
        nft = MyNFT(nftProxy);
        marketV1 = NftMarketV1(marketProxy);

        // 3. mint 一个 NFT 给 seller（tokenId = 1）
        vm.prank(address(this)); // owner = 测试合约
        nft.mint(seller, "ipfs://token1");

        // 4. seller 一次性 approveAll 给市场（和题目要求对应）
        vm.prank(seller);
        nft.setApprovalForAll(marketProxy, true);
    }

    function testUpgradeAndListWithSig() public {
        uint256 tokenId1 = 1;
        uint256 price1 = 1 ether;

        /* ----------------------- 1. 在 V1 正常上架 list ----------------------- */

        vm.prank(seller);
        marketV1.list(tokenId1, price1);

        (address s1, uint256 p1) = marketV1.listings(tokenId1);
        assertEq(s1, seller, "V1: seller mismatch");
        assertEq(p1, price1, "V1: price mismatch");

        /* --------------------------- 2. 升级到 V2 ---------------------------- */

        // 简单版：不带 Options，直接升级
        Upgrades.upgradeProxy(
            marketProxy,
            "NftMarketV2.sol",
            "" // 不需要在升级时额外调用函数
        );

        marketV2 = NftMarketV2(marketProxy);

        // 升级后，旧状态应保持一致
        (address s1After, uint256 p1After) = marketV2.listings(tokenId1);
        assertEq(s1After, seller, "V2: seller should be kept");
        assertEq(p1After, price1, "V2: price should be kept");

        /* ------------------- 3. 测试 V2 的 listWithSig 功能 ------------------ */

        // 再 mint 一枚 NFT（tokenId = 2）
        vm.prank(address(this));
        nft.mint(seller, "ipfs://token2");
        uint256 tokenId2 = 2;
        uint256 price2 = 2 ether;

        // 再确认一下 seller 仍然 approveAll 给 market
        assertTrue(
            nft.isApprovedForAll(seller, marketProxy),
            "seller should have approved market"
        );

        // 3.1 获取 digest & nonce（V2 提供的辅助函数）
        (bytes32 digest, uint256 nonce) = marketV2.getListingDigest(
            tokenId2,
            price2,
            seller
        );

        // 3.2 构造 "Ethereum Signed Message" 风格的 hash（模拟 signMessage）
        bytes32 ethSignedMessage = keccak256(
            abi.encodePacked("\x19Ethereum Signed Message:\n32", digest)
        );

        // 3.3 用 seller 的私钥在本地签名（vm.sign）
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(sellerPk, ethSignedMessage);

        // 3.4 使用离线签名在 V2 中上架：调用方可以是任何人，这里用 buyer 模拟
        vm.prank(buyer);
        marketV2.listWithSig(tokenId2, price2, seller, v, r, s);

        // 3.5 检查 listing 是否创建成功
        (address s2, uint256 p2) = marketV2.listings(tokenId2);
        assertEq(s2, seller, "V2: listWithSig seller mismatch");
        assertEq(p2, price2, "V2: listWithSig price mismatch");

        // 3.6 检查防重放逻辑：digest 已使用，nonce 自增
        assertTrue(marketV2.usedDigests(digest), "digest should be marked used");
        assertEq(
            marketV2.nonces(seller),
            nonce + 1,
            "seller nonce should be incremented"
        );

        // 再次使用同一个签名应失败（防重放）
        vm.prank(buyer);
        vm.expectRevert(bytes("digest used"));
        marketV2.listWithSig(tokenId2, price2, seller, v, r, s);
    }
}

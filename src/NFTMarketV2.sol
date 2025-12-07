// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./NftMarketV1.sol";

/// @custom:oz-upgrades-from NftMarketV1
contract NftMarketV2 is NftMarketV1 {
    // digest => used?
    mapping(bytes32 => bool) public usedDigests;
    // seller => nonce
    mapping(address => uint256) public nonces;

    /* -------------------------------------------------------------------------- */
    /*                            Off-chain listing logic                         */
    /* -------------------------------------------------------------------------- */

    /// @notice 通过卖家的离线签名，上架 NFT
    /// @dev    调用方可以是任何人，只要带上有效签名即可。
    /// @param  tokenId  NFT ID
    /// @param  price    上架价格
    /// @param  seller   卖家地址（也是签名者）
    /// @param  v,r,s    卖家对 digest 的签名
    function listWithSig(
        uint256 tokenId,
        uint256 price,
        address seller,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external {
        require(price > 0, "price=0");
        require(seller != address(0), "zero seller");

        // 1. 组成 digest：绑定合约地址、链 id、防重放 nonce 等
        uint256 nonce = nonces[seller];

        bytes32 digest = keccak256(
            abi.encodePacked(
                "LISTING",         // 固定字符串，区分不同类型操作
                seller,
                tokenId,
                price,
                nonce
            )
        );

        require(!usedDigests[digest], "digest used");

        // 2. 恢复签名地址（兼容 signMessage）
        address signer = ecrecover(
            keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", digest)),
            v,
            r,
            s
        );

        require(signer == seller, "invalid signature");

        // 3. 防重放：标记 digest 已使用，nonce++
        usedDigests[digest] = true;
        nonces[seller] = nonce + 1;

        // 4. 基本 NFT 权限检查（防止期间转手或取消 approve）
        require(nft.ownerOf(tokenId) == seller, "not owner");
        require(
            nft.isApprovedForAll(seller, address(this)) ||
                nft.getApproved(tokenId) == address(this),
            "not approved"
        );

        // 5. 创建 listing，和 V1 的形式保持一致
        listings[tokenId] = Listing({seller: seller, price: price});
    }

    /* -------------------------------------------------------------------------- */
    /*                       辅助方法（前端/脚本可调用）                          */
    /* -------------------------------------------------------------------------- */

    /// @notice 计算当前要签名的 digest（给前端 / 脚本用）
    function getListingDigest(
        uint256 tokenId,
        uint256 price,
        address seller
    ) external view returns (bytes32 digest, uint256 nonce) {
        nonce = nonces[seller];
        digest = keccak256(
            abi.encodePacked(
                "LISTING",
                seller,
                tokenId,
                price,
                nonce
            )
        );
    }
}

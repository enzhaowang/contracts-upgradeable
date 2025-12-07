// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts-upgradeable/token/ERC721/IERC721Upgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

contract NftMarketV1 is Initializable, OwnableUpgradeable {
    struct Listing {
        address seller;
        uint256 price;
    }

    IERC721Upgradeable public nft;
    mapping(uint256 => Listing) public listings;

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(address _nft) public initializer {
        __Ownable_init();
        nft = IERC721Upgradeable(_nft);
    }

    /// 普通 on-chain list
    function list(uint256 tokenId, uint256 price) external {
        require(price > 0, "price=0");
        require(nft.ownerOf(tokenId) == msg.sender, "not owner");
        require(
            nft.isApprovedForAll(msg.sender, address(this)) ||
                nft.getApproved(tokenId) == address(this),
            "not approved"
        );

        listings[tokenId] = Listing({seller: msg.sender, price: price});
    }

    function cancel(uint256 tokenId) external {
        Listing memory lst = listings[tokenId];
        require(lst.seller == msg.sender, "not seller");
        delete listings[tokenId];
    }

    function buy(uint256 tokenId) external payable {
        Listing memory lst = listings[tokenId];
        require(lst.price > 0, "not listed");
        require(msg.value == lst.price, "wrong price");

        delete listings[tokenId];

        payable(lst.seller).transfer(msg.value);
        nft.safeTransferFrom(lst.seller, msg.sender, tokenId);
    }

    // 为了以后升级预留空间
    uint256[50] private __gap;
}

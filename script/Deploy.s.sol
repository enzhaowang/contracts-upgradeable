// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import {Upgrades} from "openzeppelin-foundry-upgrades/Upgrades.sol";

import {MyNFT} from "../src/MyNFT.sol";
import {NftMarketV1} from "../src/NftMarketV1.sol";

contract Deploy is Script {
    function run() external {
        // 从环境变量读取私钥：forge script ... --env PRIVATE_KEY=...
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(pk);

        vm.startBroadcast(pk);

        // 1. 部署 MyNFT 的 transparent proxy
        address nftProxy = Upgrades.deployTransparentProxy(
            "MyNFT.sol",                             // 实现合约在 artifacts 里的名字
            deployer,                                // ProxyAdmin owner
            abi.encodeCall(MyNFT.initialize, ("MyNFT", "MNFT"))
        );

        // 2. 部署 NftMarketV1 的 transparent proxy
        address marketProxy = Upgrades.deployTransparentProxy(
            "NftMarketV1.sol",
            deployer,
            abi.encodeCall(NftMarketV1.initialize, (nftProxy))
        );

        console2.log("Deployer        :", deployer);
        console2.log("MyNFT proxy     :", nftProxy);
        console2.log("NftMarket proxy :", marketProxy);

        vm.stopBroadcast();
    }
}

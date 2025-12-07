// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import {Upgrades} from "openzeppelin-foundry-upgrades/Upgrades.sol";

contract UpgradeMarketV2 is Script {
    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address marketProxy = vm.envAddress("MARKET_PROXY"); // 部署后填 env

        vm.startBroadcast(pk);

        Upgrades.upgradeProxy(
            marketProxy,
            "NftMarketV2.sol",
            "" // 这里如果你想在 upgrade 时调用 reinitializer，可以 encodeCall 填到这里
        );

        console2.log("Market proxy upgraded to V2 at:", marketProxy);

        vm.stopBroadcast();
    }
}

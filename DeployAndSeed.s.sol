// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Script} from "forge-std/Script.sol";
import {MyToken} from "./MyToken.sol";

/// @notice 在本地 Anvil 上复现之前发行的 MyToken 并生成若干笔 Transfer 事件用于索引演示
contract DeployAndSeed is Script {
    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerKey);
        address alice = vm.envAddress("ADDR_ALICE");
        address bob = vm.envAddress("ADDR_BOB");

        vm.startBroadcast(deployerKey);
        MyToken token = new MyToken();
        token.transfer(alice, 12_500 * 10 ** 18);
        token.transfer(bob, 8_000 * 10 ** 18);
        // 用另一账户把一部分代币转回部署者，产生双向转账
        vm.stopBroadcast();

        uint256 aliceKey = vm.envUint("PRIVATE_KEY_ALICE");
        vm.startBroadcast(aliceKey);
        token.transfer(deployer, 2_000 * 10 ** 18);
        token.transfer(bob, 500 * 10 ** 18);
        vm.stopBroadcast();
    }
}

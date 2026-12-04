// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {IPool} from "src/interfaces/IPool.sol";

interface IPoolPauserView {
    function owner() external view returns (address);
    function pauser() external view returns (address);
    function paused() external view returns (bool);
}

/// @notice Delegates the pause right of the Arbitrum One Pool to a new pauser.
///         `unpause()` stays owner-only; the owner can still pause.
/// @dev Plain forge-std Script (no BaseScript). Signs via Ledger:
///
///   forge script script/setup/SetPauser.s.sol --sig "check()" --rpc-url https://arb1.arbitrum.io/rpc
///   forge script script/setup/SetPauser.s.sol --rpc-url https://arb1.arbitrum.io/rpc \
///     --ledger --mnemonic-derivation-paths "m/44'/60'/0'/0/0" \
///     --sender 0xa285717BfD608468566bfBda742b56b1177494f7 --broadcast
contract SetPauserScript is Script {
    address public constant POOL = 0x440742eC033F463bE5a1F66Bc2C954706cb03F3E;
    address public constant OWNER = 0xa285717BfD608468566bfBda742b56b1177494f7;

    /// Pauser set at deploy (deployments/arbitrum-one-2026-11-16.json).
    address public constant OLD_PAUSER = 0x50887b9a36E734cF861FE236fA6b4bE68D205113;
    address public constant NEW_PAUSER = 0xb55E687279DfF8F48498f53F3BF7cF82F26e13d3;

    function check() public view {
        require(block.chainid == 42161, "not Arbitrum One");
        require(POOL.code.length > 0, "pool has no code");
        require(IPoolPauserView(POOL).owner() == OWNER, "unexpected pool owner");
        require(IPoolPauserView(POOL).pauser() == OLD_PAUSER, "unexpected current pauser");
        require(NEW_PAUSER != address(0) && NEW_PAUSER != OLD_PAUSER, "bad new pauser");
        console.log("preflight ok; current pauser", OLD_PAUSER);
    }

    function run() external {
        check();

        vm.startBroadcast();
        IPool(POOL).setPauser(NEW_PAUSER);
        vm.stopBroadcast();

        require(IPoolPauserView(POOL).pauser() == NEW_PAUSER, "pauser not updated");
        require(IPoolPauserView(POOL).owner() == OWNER, "owner changed");
        require(!IPoolPauserView(POOL).paused(), "pool unexpectedly paused");
        console.log("pauser updated to", NEW_PAUSER);
    }
}

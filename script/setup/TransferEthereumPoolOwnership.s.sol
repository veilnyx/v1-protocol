// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console} from "forge-std/Script.sol";

interface IPoolOwnershipEth {
    function owner() external view returns (address);
    function pauser() external view returns (address);
    function paused() external view returns (bool);
    function transferOwnership(address newOwner) external;
}

/// @notice Transfers ownership of the Ethereum mainnet Pool from the Ledger owner
///         to the wallet that now owns the Arbitrum One pool. IRREVERSIBLE and
///         single-step: the new owner takes over immediately.
/// @dev Only the Pool's ownership moves. The Paymaster has its own owner() and is
///      NOT affected by this script. The pool's pauser is unchanged.
///      Plain forge-std Script (BaseScript reverts on chain 1). Signs via Ledger:
///
///   forge script script/setup/TransferEthereumPoolOwnership.s.sol --sig "check()" --rpc-url https://ethereum-rpc.publicnode.com
///   forge script script/setup/TransferEthereumPoolOwnership.s.sol --rpc-url https://ethereum-rpc.publicnode.com \
///     --ledger --mnemonic-derivation-paths "m/44'/60'/0'/0/0" \
///     --sender 0xa285717BfD608468566bfBda742b56b1177494f7 --broadcast
contract TransferEthereumPoolOwnershipScript is Script {
    address public constant POOL = 0x4cEcb7F987d220fe2E8608149fa76ed6d021Ad11;
    address public constant OWNER = 0xa285717BfD608468566bfBda742b56b1177494f7;
    address public constant NEW_OWNER = 0xb55E687279DfF8F48498f53F3BF7cF82F26e13d3;

    /// Pauser currently set on the Ethereum pool; must be unchanged by this script.
    address public constant PAUSER = 0x50887b9a36E734cF861FE236fA6b4bE68D205113;

    function check() public view {
        require(block.chainid == 1, "not Ethereum mainnet");
        require(POOL.code.length > 0, "pool has no code");
        require(IPoolOwnershipEth(POOL).owner() == OWNER, "unexpected pool owner");
        require(IPoolOwnershipEth(POOL).pauser() == PAUSER, "unexpected pauser");
        require(NEW_OWNER != address(0) && NEW_OWNER != OWNER, "bad new owner");
        require(NEW_OWNER.code.length == 0, "new owner is a contract, review before sending");
        console.log("preflight ok; transferring Ethereum pool ownership to", NEW_OWNER);
    }

    function run() external {
        check();
        bool pausedBefore = IPoolOwnershipEth(POOL).paused();

        vm.startBroadcast();
        IPoolOwnershipEth(POOL).transferOwnership(NEW_OWNER);
        vm.stopBroadcast();

        require(IPoolOwnershipEth(POOL).owner() == NEW_OWNER, "owner not updated");
        require(IPoolOwnershipEth(POOL).pauser() == PAUSER, "pauser changed");
        require(IPoolOwnershipEth(POOL).paused() == pausedBefore, "pause state changed");
        console.log("Ethereum pool owner is now", NEW_OWNER);
    }
}

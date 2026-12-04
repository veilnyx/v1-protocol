// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console} from "forge-std/Script.sol";

interface IPoolOwnership {
    function owner() external view returns (address);
    function pauser() external view returns (address);
    function paused() external view returns (bool);
    function transferOwnership(address newOwner) external;
}

/// @notice Transfers ownership of the Arbitrum One Pool from the Ledger owner to
///         the pauser wallet. IRREVERSIBLE and single-step: the new owner takes
///         over immediately, and only it can then unpause / setPauser / upgrade
///         / transfer ownership again.
/// @dev Intended order: (1) the pauser wallet calls pause(), (2) this script,
///      (3) the new owner calls unpause() to prove it controls the owner role.
///      `check()` therefore requires the pool to be paused by the pauser wallet.
///      Plain forge-std Script (no BaseScript). Signs via Ledger:
///
///   forge script script/setup/TransferPoolOwnership.s.sol --sig "check()" --rpc-url https://arb1.arbitrum.io/rpc
///   forge script script/setup/TransferPoolOwnership.s.sol --rpc-url https://arb1.arbitrum.io/rpc \
///     --ledger --mnemonic-derivation-paths "m/44'/60'/0'/0/0" \
///     --sender 0xa285717BfD608468566bfBda742b56b1177494f7 --broadcast
contract TransferPoolOwnershipScript is Script {
    address public constant POOL = 0x440742eC033F463bE5a1F66Bc2C954706cb03F3E;
    address public constant OWNER = 0xa285717BfD608468566bfBda742b56b1177494f7;
    address public constant NEW_OWNER = 0xb55E687279DfF8F48498f53F3BF7cF82F26e13d3;

    function check() public view {
        require(block.chainid == 42161, "not Arbitrum One");
        require(POOL.code.length > 0, "pool has no code");
        require(IPoolOwnership(POOL).owner() == OWNER, "unexpected pool owner");
        require(IPoolOwnership(POOL).pauser() == NEW_OWNER, "new owner is not the pauser");
        require(IPoolOwnership(POOL).paused(), "pool not paused: pauser test not done");
        require(NEW_OWNER != address(0) && NEW_OWNER != OWNER, "bad new owner");
        require(NEW_OWNER.code.length == 0, "new owner is a contract, review before sending");
        console.log("preflight ok; pool is paused, transferring ownership to", NEW_OWNER);
    }

    function run() external {
        check();

        vm.startBroadcast();
        IPoolOwnership(POOL).transferOwnership(NEW_OWNER);
        vm.stopBroadcast();

        require(IPoolOwnership(POOL).owner() == NEW_OWNER, "owner not updated");
        require(IPoolOwnership(POOL).pauser() == NEW_OWNER, "pauser changed");
        require(IPoolOwnership(POOL).paused(), "pool unpaused unexpectedly");
        console.log("owner is now", NEW_OWNER, "- pool still paused; call unpause() from it");
    }
}

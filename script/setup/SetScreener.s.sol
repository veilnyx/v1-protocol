// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {IPool} from "src/interfaces/IPool.sol";
import {IScreener} from "src/interfaces/IScreener.sol";
import {ISanctionsList} from "src/interfaces/ISanctionsList.sol";

interface IPoolView {
    function owner() external view returns (address);
    function screener() external view returns (address);
}

/// @notice Points the mainnet Pool's sanctions screener at the RedStone
///         SanctionsRegistry (successor to the Chainalysis oracle).
/// @dev Plain forge-std Script (BaseScript reverts on chain 1). Signs via Ledger:
///
///   forge script script/setup/SetScreener.s.sol --sig "check()" --rpc-url $RPC_ETHEREUM_MAINNET
///   forge script script/setup/SetScreener.s.sol --rpc-url $RPC_ETHEREUM_MAINNET \
///     --ledger --mnemonic-derivation-paths "m/44'/60'/0'/0/0" \
///     --sender 0xa285717BfD608468566bfBda742b56b1177494f7 --broadcast
contract SetScreenerScript is Script {
    address public constant POOL = 0x4cEcb7F987d220fe2E8608149fa76ed6d021Ad11;
    address public constant OWNER = 0xa285717BfD608468566bfBda742b56b1177494f7;

    /// Chainalysis sanctions oracle (current).
    address public constant OLD_SCREENER = 0x40C57923924B5c5c5455c48D93317139ADDaC8fb;
    /// RedStone SanctionsRegistry (TransparentUpgradeableProxy).
    address public constant NEW_SCREENER = 0x574Ad490fE8087B580DB227a8Ca7EfB7C19Dc8C4;

    /// OFAC-listed (Lazarus / Ronin exploiter) — flagged by both lists.
    address internal constant SANCTIONED = 0x098B716B8Aaf21512996dC57EB0615e2383E2f96;

    function check() public view {
        require(block.chainid == 1, "not mainnet");
        require(IPoolView(POOL).owner() == OWNER, "unexpected pool owner");
        require(
            IPoolView(POOL).screener() == OLD_SCREENER,
            "unexpected current screener"
        );
        require(NEW_SCREENER.code.length > 0, "new screener has no code");

        // Interface compatibility: Pool only calls isSanctioned(address) -> bool.
        ISanctionsList s = ISanctionsList(NEW_SCREENER);
        require(s.isSanctioned(SANCTIONED), "new screener misses known sanctioned addr");
        require(!s.isSanctioned(OWNER), "owner flagged");
        require(!s.isSanctioned(POOL), "pool flagged");
        require(!s.isSanctioned(address(0)), "zero addr flagged");
        require(
            ISanctionsList(OLD_SCREENER).isSanctioned(SANCTIONED),
            "old screener sanity"
        );
        console.log("preflight ok");
    }

    function run() external {
        check();

        vm.startBroadcast();
        IPool(POOL).setScreener(IScreener(NEW_SCREENER));
        vm.stopBroadcast();

        require(
            IPoolView(POOL).screener() == NEW_SCREENER,
            "screener not updated"
        );
        console.log("screener updated to", NEW_SCREENER);
    }
}

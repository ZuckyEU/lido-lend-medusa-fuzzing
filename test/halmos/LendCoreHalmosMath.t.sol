// SPDX-License-Identifier: MIT
pragma solidity =0.8.36;

import {SymTest} from "halmos-cheatcodes/SymTest.sol";
import {Test} from "forge-std/Test.sol";

import {SharesMathLib} from "../../src/libraries/SharesMathLib.sol";

contract LendCoreHalmosMathTest is SymTest, Test {
    /// @dev Keep products below 2^256 so mulDiv takes its simple 256-bit path. 1e24 is ~1M tokens at 18 decimals.
    uint256 internal constant MAX_MATH = 1e24;

    /// @notice Supply-side round trip: deposit assets (shares down) then redeem shares (assets down) must not yield more assets.
    function check_supplyRoundTrip_noFreeAssets(uint256 assets, uint256 totalAssets, uint256 totalShares) public {
        vm.assume(assets <= MAX_MATH);
        vm.assume(totalAssets <= MAX_MATH);
        vm.assume(totalShares <= MAX_MATH);
        uint256 shares = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        uint256 back = SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        assert(back <= assets);
    }

    /// @notice Borrow-side: borrowing assets mints debt shares up; debt value (assets up) must be >= borrowed assets.
    function check_borrowRoundTrip_noDebtUnderstatement(uint256 assets, uint256 totalAssets, uint256 totalShares) public {
        vm.assume(assets > 0 && assets <= MAX_MATH);
        vm.assume(totalAssets <= MAX_MATH);
        vm.assume(totalShares <= MAX_MATH);
        uint256 shares = SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        uint256 debt = SharesMathLib.toAssetsUp(shares, totalAssets, totalShares);
        assert(debt >= assets);
    }

    /// @notice Withdraw rounding: burning sharesUp(assets) must return at least the requested assets.
    function check_withdrawSharesUp_coversAssets(uint256 assets, uint256 totalAssets, uint256 totalShares) public {
        vm.assume(assets <= MAX_MATH);
        vm.assume(totalAssets <= MAX_MATH);
        vm.assume(totalShares <= MAX_MATH);
        uint256 shares = SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        uint256 covered = SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        assert(covered >= assets);
    }
}

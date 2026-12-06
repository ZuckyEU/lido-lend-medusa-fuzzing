// SPDX-License-Identifier: MIT
pragma solidity =0.8.36;

import {SymTest} from "halmos-cheatcodes/SymTest.sol";
import {Test} from "forge-std/Test.sol";

import {SharesMathLib} from "../../src/libraries/SharesMathLib.sol";

/// @dev BOUNDED COPY for timeout retries: amounts/shares/totals/collateral/price bounded to < 2**32.
/// @dev Symbolic checks use cvc5-int with inputs bounded below 2^256 products.
///      The bounds are deliberately below realistic token supplies so the integer
///      solver can close the checked-arithmetic guards instead of timing out.
contract LendCoreHalmosMathBoundedTest is SymTest, Test {
    uint256 internal constant MAX_MATH = uint256(type(uint32).max); // < 2**32 as requested (weaker proof)

    /// @notice Supply-side round trip: deposit assets (shares down) then redeem shares (assets down) must not yield more assets.
    function check_supplyRoundTrip_noFreeAssets(uint256 assets, uint256 totalAssets, uint256 totalShares) public {
        vm.assume(assets <= MAX_MATH);
        vm.assume(totalAssets <= MAX_MATH);
        vm.assume(totalShares <= MAX_MATH);
        uint256 shares = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        uint256 back = SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        assert(back <= assets);
    }

    /// @notice Borrow-side at a 1:1 share price: sharesUp then assetsUp must not understate debt.
    function check_borrowRoundTrip_atPar(uint256 assets) public {
        _checkBorrowRoundTrip(assets, 1e18, 1e18);
    }

    /// @notice Borrow-side when one share is worth many assets.
    function check_borrowRoundTrip_highPrice(uint256 assets) public {
        _checkBorrowRoundTrip(assets, 1e24, 1e18);
    }

    /// @notice Borrow-side when one share is worth less than one asset.
    function check_borrowRoundTrip_lowPrice(uint256 assets) public {
        _checkBorrowRoundTrip(assets, 1e18, 1e24);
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

    function _checkBorrowRoundTrip(uint256 assets, uint256 totalAssets, uint256 totalShares) internal {
        vm.assume(assets > 0 && assets <= MAX_MATH);
        uint256 shares = SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        uint256 debt = SharesMathLib.toAssetsUp(shares, totalAssets, totalShares);
        assert(debt >= assets);
    }
}

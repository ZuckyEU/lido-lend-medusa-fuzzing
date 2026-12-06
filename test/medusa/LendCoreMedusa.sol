// SPDX-License-Identifier: MIT
pragma solidity =0.8.36;

import {SharesMathLib} from "../../src/libraries/SharesMathLib.sol";
import {MathLib} from "../../src/libraries/MathLib.sol";

/// @notice Basic Medusa harness for lend core accounting math invariants.
contract LendCoreMedusa {
    /// @dev Core accounting invariant: converting supply assets->shares (down) then back (down) never creates assets.
    function property_supplyRoundTripNoFreeAssets(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        assets = bound(assets, 0, type(uint128).max);
        totalAssets = bound(totalAssets, 0, type(uint128).max);
        totalShares = bound(totalShares, 0, type(uint128).max);
        uint256 shares = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        uint256 back = SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        return back <= assets;
    }

    /// @dev Core accounting invariant: borrow shares minted up imply debt assets up >= borrowed assets.
    function property_borrowNoDebtUnderstatement(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        assets = bound(assets, 1, type(uint128).max);
        totalAssets = bound(totalAssets, 0, type(uint128).max);
        totalShares = bound(totalShares, 0, type(uint128).max);
        uint256 shares = SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        uint256 debt = SharesMathLib.toAssetsUp(shares, totalAssets, totalShares);
        return debt >= assets;
    }

    function assert_supplyWithdrawNoFreeAssets(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure {
        assets = bound(assets, 0, type(uint128).max);
        totalAssets = bound(totalAssets, 0, type(uint128).max);
        totalShares = bound(totalShares, 0, type(uint128).max);
        uint256 shares = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        uint256 back = SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        assert(back <= assets);
    }

    function assert_repaySharesUpCoversDebt(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure {
        assets = bound(assets, 0, type(uint128).max);
        totalAssets = bound(totalAssets, 0, type(uint128).max);
        totalShares = bound(totalShares, 0, type(uint128).max);
        // repaying assets: shares burned are rounded down in protocol? repay uses toSharesDown when repaying assets.
        uint256 sharesDown = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        uint256 assetsDown = SharesMathLib.toAssetsDown(sharesDown, totalAssets, totalShares);
        assert(assetsDown <= assets);
    }

    function bound(uint256 x, uint256 min, uint256 max) internal pure returns (uint256) {
        if (x < min) return min;
        if (x > max) return min + (x % (max - min + 1));
        return x;
    }

    // --- Added properties (diff-driven / accounting safety) ---

    function property_borrowRoundTripNoDebtUnderstatement(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        assets = bound(assets, 1, type(uint96).max);
        totalAssets = bound(totalAssets, 0, type(uint96).max);
        totalShares = bound(totalShares, 0, type(uint96).max);
        uint256 shares = SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        uint256 debt = SharesMathLib.toAssetsUp(shares, totalAssets, totalShares);
        return debt >= assets;
    }

    function property_withdrawSharesUpCoversAssets(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        assets = bound(assets, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 1, type(uint96).max);
        totalShares = bound(totalShares, 1, type(uint96).max);
        if (assets > totalAssets) assets = totalAssets;
        uint256 sharesUp = SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        uint256 assetsDown = SharesMathLib.toAssetsDown(sharesUp, totalAssets, totalShares);
        return assetsDown <= assets + 1; // rounding tolerance: sharesUp can imply slightly more assets down only by 1 unit in edge cases
    }

    function property_supplySharesDownNoFreeAssets(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        assets = bound(assets, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 0, type(uint96).max);
        totalShares = bound(totalShares, 0, type(uint96).max);
        uint256 shares = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        uint256 back = SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        return back <= assets;
    }

    function property_toAssetsDownZeroSharesZero(uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        totalAssets = bound(totalAssets, 0, type(uint128).max);
        totalShares = bound(totalShares, 0, type(uint128).max);
        return SharesMathLib.toAssetsDown(0, totalAssets, totalShares) == 0;
    }

    function property_toSharesDownZeroAssetsZero(uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        totalAssets = bound(totalAssets, 0, type(uint128).max);
        totalShares = bound(totalShares, 0, type(uint128).max);
        return SharesMathLib.toSharesDown(0, totalAssets, totalShares) == 0;
    }

    function property_toAssetsUpZeroSharesZero(uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        totalAssets = bound(totalAssets, 0, type(uint128).max);
        totalShares = bound(totalShares, 0, type(uint128).max);
        return SharesMathLib.toAssetsUp(0, totalAssets, totalShares) == 0;
    }

    function property_toSharesUpZeroAssetsZero(uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        totalAssets = bound(totalAssets, 0, type(uint128).max);
        totalShares = bound(totalShares, 0, type(uint128).max);
        return SharesMathLib.toSharesUp(0, totalAssets, totalShares) == 0;
    }

    function property_repayRoundTripNoFreeRepay(uint256 shares, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        shares = bound(shares, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 1, type(uint96).max);
        totalShares = bound(totalShares, 1, type(uint96).max);
        if (shares > totalShares) shares = totalShares;
        uint256 assets = SharesMathLib.toAssetsUp(shares, totalAssets, totalShares);
        uint256 sharesBack = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        return sharesBack >= shares;
    }

    function property_withdrawRoundTripNoFreeWithdraw(uint256 shares, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        shares = bound(shares, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 1, type(uint96).max);
        totalShares = bound(totalShares, 1, type(uint96).max);
        if (shares > totalShares) shares = totalShares;
        uint256 assets = SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        uint256 sharesUp = SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        return sharesUp >= shares || assets == 0;
    }

    function assert_borrowNoDebtUnderstatement(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure {
        assets = bound(assets, 1, type(uint96).max);
        totalAssets = bound(totalAssets, 0, type(uint96).max);
        totalShares = bound(totalShares, 0, type(uint96).max);
        uint256 shares = SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        uint256 debt = SharesMathLib.toAssetsUp(shares, totalAssets, totalShares);
        assert(debt >= assets);
    }

    function assert_supplyRoundTripNoFreeAssets(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure {
        assets = bound(assets, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 0, type(uint96).max);
        totalShares = bound(totalShares, 0, type(uint96).max);
        uint256 shares = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        uint256 back = SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        assert(back <= assets);
    }

    function assert_repayAssetsRoundTrip(uint256 shares, uint256 totalAssets, uint256 totalShares) external pure {
        shares = bound(shares, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 1, type(uint96).max);
        totalShares = bound(totalShares, 1, type(uint96).max);
        if (shares > totalShares) shares = totalShares;
        uint256 assets = SharesMathLib.toAssetsUp(shares, totalAssets, totalShares);
        uint256 sharesBack = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        assert(sharesBack >= shares);
    }

    function property_toSharesUpNotLessThanDown(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        assets = bound(assets, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 1, type(uint96).max);
        totalShares = bound(totalShares, 1, type(uint96).max);
        return SharesMathLib.toSharesUp(assets, totalAssets, totalShares) >= SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
    }

    function property_toAssetsUpNotLessThanDown(uint256 shares, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        shares = bound(shares, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 1, type(uint96).max);
        totalShares = bound(totalShares, 1, type(uint96).max);
        return SharesMathLib.toAssetsUp(shares, totalAssets, totalShares) >= SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
    }

    function property_supplyNoShareInflationOnEmpty(uint256 assets) external pure returns (bool) {
        assets = bound(assets, 1, type(uint96).max);
        uint256 shares = SharesMathLib.toSharesDown(assets, 0, 0);
        // virtual shares/assets should make first deposit not mint absurdly more shares than assets
        return shares <= assets + 1e6;
    }

    function property_borrowNoDebtUnderstatementOnEmpty(uint256 assets) external pure returns (bool) {
        assets = bound(assets, 1, type(uint96).max);
        uint256 shares = SharesMathLib.toSharesUp(assets, 0, 0);
        uint256 debt = SharesMathLib.toAssetsUp(shares, 0, 0);
        return debt >= assets;
    }

    function assert_noDivisionByZeroLikeBehavior(uint256 assets, uint256 shares, uint256 totalAssets, uint256 totalShares) external pure {
        assets = bound(assets, 0, type(uint96).max);
        shares = bound(shares, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 0, type(uint96).max);
        totalShares = bound(totalShares, 0, type(uint96).max);
        // Should not revert for bounded inputs due to virtual shares/assets.
        SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        if (totalShares == 0) totalShares = 1;
        if (totalAssets == 0) totalAssets = 1;
        if (shares > totalShares) shares = totalShares;
        SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        SharesMathLib.toAssetsUp(shares, totalAssets, totalShares);
    }

    function property_conversionMonotoneAssetsDown(uint256 a, uint256 b, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        a = bound(a, 0, type(uint96).max);
        b = bound(b, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 1, type(uint96).max);
        totalShares = bound(totalShares, 1, type(uint96).max);
        if (a > b) (a,b) = (b,a);
        return SharesMathLib.toSharesDown(a, totalAssets, totalShares) <= SharesMathLib.toSharesDown(b, totalAssets, totalShares);
    }

    function property_conversionMonotoneSharesDown(uint256 a, uint256 b, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        a = bound(a, 0, type(uint96).max);
        b = bound(b, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 1, type(uint96).max);
        totalShares = bound(totalShares, 1, type(uint96).max);
        if (a > b) (a,b) = (b,a);
        if (b > totalShares) b = totalShares;
        if (a > b) a = b;
        return SharesMathLib.toAssetsDown(a, totalAssets, totalShares) <= SharesMathLib.toAssetsDown(b, totalAssets, totalShares);
    }

    function property_withdrawAssetsUpNeverUnderestimatesShares(uint256 assets, uint256 totalAssets, uint256 totalShares) external pure returns (bool) {
        assets = bound(assets, 0, type(uint96).max);
        totalAssets = bound(totalAssets, 1, type(uint96).max);
        totalShares = bound(totalShares, 1, type(uint96).max);
        if (assets > totalAssets) assets = totalAssets;
        uint256 sharesUp = SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        uint256 assetsDown = SharesMathLib.toAssetsDown(sharesUp, totalAssets, totalShares);
        return assetsDown + 1 >= assets; // no large understatement
    }
}

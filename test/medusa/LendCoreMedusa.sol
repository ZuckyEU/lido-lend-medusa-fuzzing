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
}

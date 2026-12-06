// SPDX-License-Identifier: MIT
pragma solidity =0.8.36;

import {ExpLib} from "../../src/adaptive-curve-irm/libraries/ExpLib.sol";

/// @notice Basic Medusa harness for lend-irm tight math (ExpLib).
contract LendIrmMedusa {
    function property_wExp_knownPointsNonNegative() external pure returns (bool) {
        int256[6] memory xs = [int256(-100e18), -41.5e18, -1e18, 0, 1e18, ExpLib.WEXP_UPPER_BOUND];
        for (uint256 i; i < xs.length; i++) {
            if (ExpLib.wExp(xs[i]) < 0) return false;
        }
        return true;
    }

    function property_wExp_zeroIsOne() external pure returns (bool) {
        return ExpLib.wExp(0) == 1e18;
    }

    function assert_wExp_noNegativeOrUnexpectedRevert(int256 x) external pure {
        // Focus on the practical domain; extreme negatives are handled (return 0), extreme positives clip.
        if (x < -1_000e18 || x > 200e18) return;
        int256 r = ExpLib.wExp(x);
        assert(r >= 0);
    }

    function assert_wExp_belowLnWeiIsZero(int256 x) external pure {
        if (x >= ExpLib.LN_WEI_INT) return;
        int256 r = ExpLib.wExp(x);
        assert(r == 0);
    }

    // --- Added properties (diff-driven / math safety) ---

    function property_wExp_lnWeiMinusOneIsZero() external pure returns (bool) {
        return ExpLib.wExp(ExpLib.LN_WEI_INT - 1) == 0;
    }

    function property_wExp_upperBoundIsPositive() external pure returns (bool) {
        return ExpLib.wExp(ExpLib.WEXP_UPPER_BOUND) > 0;
    }

    function property_wExp_smallPositiveNotLessThanOne() external pure returns (bool) {
        return ExpLib.wExp(1) >= 1e18;
    }

    function property_wExp_smallNegativeNotAboveOne() external pure returns (bool) {
        return ExpLib.wExp(-1) <= 1e18;
    }

    function property_wExp_nonNegativeDomain() external pure returns (bool) {
        int256[8] memory xs = [int256(-1000e18), -100e18, -42e18, -1, 0, 1, 42e18, ExpLib.WEXP_UPPER_BOUND];
        for (uint256 i; i < xs.length; i++) {
            if (ExpLib.wExp(xs[i]) < 0) return false;
        }
        return true;
    }

    function assert_wExp_noNegativeOrUnexpectedRevert_wide(int256 x) external pure {
        if (x > ExpLib.WEXP_UPPER_BOUND) return;
        int256 r = ExpLib.wExp(x);
        assert(r >= 0);
    }

    function property_wExp_monotone_nearZero() external pure returns (bool) {
        // spot-check monotonicity on representative points (not a proof)
        int256 a = ExpLib.wExp(-2e18);
        int256 b = ExpLib.wExp(-1e18);
        int256 c = ExpLib.wExp(0);
        int256 d = ExpLib.wExp(1e18);
        int256 e = ExpLib.wExp(2e18);
        return a <= b && b <= c && c <= d && d <= e;
    }

    function property_wExp_upperBoundClampsPositive() external pure returns (bool) {
        // values above upper bound should clip to upper-bound result (per ExpLib behavior)
        int256 atBound = ExpLib.wExp(ExpLib.WEXP_UPPER_BOUND);
        int256 above = ExpLib.wExp(ExpLib.WEXP_UPPER_BOUND + 1e18);
        return above == atBound;
    }

    function property_wExp_veryNegativeZero() external pure returns (bool) {
        return ExpLib.wExp(-1_000e18) == 0;
    }

    function property_wExp_knownMidpoint() external pure returns (bool) {
        // wExp(ln(2)) should be around 2e18; ln(2) ~ 0.693147180559945309e18
        int256 r = ExpLib.wExp(693147180559945309);
        return r > 1.999e18 && r < 2.001e18;
    }

    function property_wExp_knownNegativeMidpoint() external pure returns (bool) {
        // wExp(ln(0.5)) ~ 0.5e18
        int256 r = ExpLib.wExp(-693147180559945309);
        return r > 0.499e18 && r < 0.501e18;
    }

    function assert_wExp_boundedOnPracticalDomain(int256 x) external pure {
        if (x < -100e18 || x > ExpLib.WEXP_UPPER_BOUND) return;
        int256 r = ExpLib.wExp(x);
        // exp(x) for x in [-100, ~93] is within [0, ~2e40] in wad? but wExp returns wad-scaled result;
        // at upper bound it should be finite and non-negative.
        assert(r >= 0);
    }

    function property_wExp_zeroBoundary() external pure returns (bool) {
        // At x = -1 (wad), exp(-1e-18) rounds to ~1e18 in wad terms.
        return ExpLib.wExp(-1) <= 1e18;
    }

    function property_wExp_lnWeiBoundary() external pure returns (bool) {
        // At exact LN_WEI_INT the function does not take the early-return branch; result is >=0.
        return ExpLib.wExp(ExpLib.LN_WEI_INT) >= 0;
    }

    function assert_wExp_monotone_pair(int256 x, int256 y) external pure {
        if (x < -100e18 || x > ExpLib.WEXP_UPPER_BOUND) return;
        if (y < -100e18 || y > ExpLib.WEXP_UPPER_BOUND) return;
        if (x > y) {
            int256 t = x; x = y; y = t;
        }
        int256 rx = ExpLib.wExp(x);
        int256 ry = ExpLib.wExp(y);
        // Monotonicity is a key safety property for rate controllers.
        assert(rx <= ry);
    }

    function property_wExp_resultWithinInt128ForSmallInputs() external pure returns (bool) {
        int256 r = ExpLib.wExp(10e18);
        return r >= 0 && r <= type(int128).max;
    }

    function assert_wExp_noOverflowOnBound(int256 x) external pure {
        if (x < ExpLib.LN_WEI_INT || x > ExpLib.WEXP_UPPER_BOUND) return;
        int256 r = ExpLib.wExp(x);
        assert(r >= 0);
    }

    function property_wExp_positiveInputPositive() external pure returns (bool) {
        return ExpLib.wExp(1e18) > 0;
    }

    function property_wExp_negativeLargeIsZero() external pure returns (bool) {
        return ExpLib.wExp(-42e18) == 0;
    }

    function assert_wExp_upperClipNeverNegative(int256 x) external pure {
        if (x <= ExpLib.WEXP_UPPER_BOUND) return;
        if (x > type(int128).max) return;
        int256 r = ExpLib.wExp(x);
        assert(r >= 0);
    }
}

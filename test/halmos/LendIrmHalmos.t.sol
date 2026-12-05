// SPDX-License-Identifier: MIT
pragma solidity =0.8.36;

import {SymTest} from "halmos-cheatcodes/SymTest.sol";
import {Test} from "forge-std/Test.sol";

import {ExpLib} from "../../src/adaptive-curve-irm/libraries/ExpLib.sol";
import {AdaptiveCurveMathLib} from "../../src/adaptive-curve-irm/libraries/AdaptiveCurveMathLib.sol";
import {WAD_INT as WAD} from "../../src/adaptive-curve-irm/libraries/MathLib.sol";

/// @dev Curve checks fix the config constants and keep only the rate symbolic.
///      This keeps the checked signed arithmetic tractable for cvc5-int while
///      still exercising both branches of the utilization curve.
contract LendIrmHalmosTest is SymTest, Test {
    /// @dev Mirrors AdaptiveCurveConfig's ceiling: 10000/year, WAD-scaled per second.
    int256 internal constant MAX_RATE_AT_TARGET = int256(10_000 ether) / int256(365 days);
    int256 internal constant STEEPNESS = 4 ether;

    /// @notice Inputs below ln(1e-18) are defined to return 0.
    function check_wExp_zeroWhenTiny(int256 x) public {
        vm.assume(x < ExpLib.LN_WEI_INT);
        vm.assume(x >= -1e24);
        assert(ExpLib.wExp(x) == 0);
    }

    /// @notice Above the clip bound wExp must return the fixed upper value.
    function check_wExp_upperClamp(int256 x) public {
        vm.assume(x >= ExpLib.WEXP_UPPER_BOUND);
        assert(ExpLib.wExp(x) == ExpLib.WEXP_UPPER_VALUE);
    }

    /// @notice Below target (negative error) the curve output is a non-negative rate.
    function check_curve_nonNegative_negativeErr(int256 rateAtTarget) public {
        vm.assume(rateAtTarget >= 0 && rateAtTarget <= MAX_RATE_AT_TARGET);
        assert(AdaptiveCurveMathLib._curve(rateAtTarget, -0.5 ether, STEEPNESS) >= 0);
    }

    /// @notice Above target (positive error) the curve output is a non-negative rate.
    function check_curve_nonNegative_positiveErr(int256 rateAtTarget) public {
        vm.assume(rateAtTarget >= 0 && rateAtTarget <= MAX_RATE_AT_TARGET);
        assert(AdaptiveCurveMathLib._curve(rateAtTarget, 0.5 ether, STEEPNESS) >= 0);
    }

    /// @notice The curve is increasing in rateAtTarget, so configured rate bounds cannot invert.
    function check_curve_monotonicInRate(int256 r1, int256 r2) public {
        vm.assume(r1 >= 0 && r1 <= r2 && r2 <= MAX_RATE_AT_TARGET);
        assert(
            AdaptiveCurveMathLib._curve(r2, 0.5 ether, STEEPNESS)
                >= AdaptiveCurveMathLib._curve(r1, 0.5 ether, STEEPNESS)
        );
    }
}

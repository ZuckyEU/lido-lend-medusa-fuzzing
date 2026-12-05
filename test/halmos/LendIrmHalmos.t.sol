// SPDX-License-Identifier: MIT
pragma solidity =0.8.36;

import {SymTest} from "halmos-cheatcodes/SymTest.sol";
import {Test} from "forge-std/Test.sol";

import {ExpLib} from "../../src/adaptive-curve-irm/libraries/ExpLib.sol";
import {AdaptiveCurveMathLib} from "../../src/adaptive-curve-irm/libraries/AdaptiveCurveMathLib.sol";
import {AdaptiveCurveParams} from "../../src/adaptive-curve-irm/interfaces/IAdaptiveCurveTypes.sol";
import {WAD_INT as WAD} from "../../src/adaptive-curve-irm/libraries/MathLib.sol";

contract LendIrmHalmosTest is SymTest, Test {
    /// @dev Mirrors AdaptiveCurveConfig's ceiling: 10000/year, WAD-scaled per second.
    int256 internal constant MAX_RATE_AT_TARGET = int256(10_000 ether) / int256(365 days);
    int256 internal constant MAX_CURVE_STEEPNESS = 100 ether;

    /// @notice Inputs below ln(1e-18) are defined to return 0.
    function check_wExp_zeroWhenTiny(int256 x) public {
        vm.assume(x < ExpLib.LN_WEI_INT);
        vm.assume(x >= -1e24);
        assert(ExpLib.wExp(x) == 0);
    }

    /// @notice In the non-negative domain wExp must never return a negative rate.
    function check_wExp_nonNegative_bounded(int256 x) public {
        vm.assume(x >= 0 && x <= 10e18);
        assert(ExpLib.wExp(x) >= 0);
    }

    /// @notice The curve output is a rate, so it must never be negative for any valid config point.
    function check_curve_nonNegative(int256 rateAtTarget, int256 err, int256 steepness) public {
        vm.assume(rateAtTarget >= 0 && rateAtTarget <= MAX_RATE_AT_TARGET);
        vm.assume(err >= -WAD && err <= WAD);
        vm.assume(steepness >= WAD && steepness <= MAX_CURVE_STEEPNESS);
        assert(AdaptiveCurveMathLib._curve(rateAtTarget, err, steepness) >= 0);
    }

    /// @notice The curve is increasing in rateAtTarget, so rate bounds cannot invert.
    function check_curve_monotonicInRate(int256 r1, int256 r2, int256 err, int256 steepness) public {
        vm.assume(r1 >= 0 && r1 <= r2 && r2 <= MAX_RATE_AT_TARGET);
        vm.assume(err >= -WAD && err <= WAD);
        vm.assume(steepness >= WAD && steepness <= MAX_CURVE_STEEPNESS);
        assert(AdaptiveCurveMathLib._curve(r2, err, steepness) >= AdaptiveCurveMathLib._curve(r1, err, steepness));
    }

    /// @notice Adaptation must clamp the new rateAtTarget into the configured [min, max] band.
    function check_newRateAtTarget_withinClamp(
        int256 startRate,
        int256 linearAdaptation,
        int256 minRate,
        int256 maxRate,
        int256 steepness
    ) public {
        vm.assume(startRate >= 0 && startRate <= MAX_RATE_AT_TARGET);
        vm.assume(linearAdaptation >= 0 && linearAdaptation <= 5e18);
        vm.assume(minRate > 0 && minRate <= maxRate && maxRate <= MAX_RATE_AT_TARGET);
        vm.assume(steepness >= WAD && steepness <= MAX_CURVE_STEEPNESS);

        AdaptiveCurveParams memory p = AdaptiveCurveParams({
            curveSteepness: steepness,
            adjustmentSpeed: 0,
            targetUtilization: WAD / 2,
            initialRateAtTarget: startRate,
            minRateAtTarget: minRate,
            maxRateAtTarget: maxRate,
            maxBorrowRate: 0
        });

        int256 r = AdaptiveCurveMathLib._newRateAtTarget(startRate, linearAdaptation, p);
        assert(r >= minRate && r <= maxRate);
    }
}

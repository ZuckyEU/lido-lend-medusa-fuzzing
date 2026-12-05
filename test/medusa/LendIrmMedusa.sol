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
}

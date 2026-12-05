// SPDX-License-Identifier: MIT
pragma solidity =0.8.36;

import {SymTest} from "halmos-cheatcodes/SymTest.sol";
import {Test} from "forge-std/Test.sol";

import {ExpLib} from "../../src/adaptive-curve-irm/libraries/ExpLib.sol";

contract LendIrmHalmosTest is SymTest, Test {
    /// @notice wExp should never return a negative value in its valid domain.
    function check_wExp_nonNegative(int256 x) public {
        vm.assume(x >= -100e18);
        vm.assume(x <= ExpLib.WEXP_UPPER_BOUND);
        int256 r = ExpLib.wExp(x);
        assert(r >= 0);
    }

    /// @notice Inputs below ln(1e-18) are defined to return 0.
    function check_wExp_zeroWhenTiny(int256 x) public {
        vm.assume(x < ExpLib.LN_WEI_INT);
        int256 r = ExpLib.wExp(x);
        assert(r == 0);
    }

    /// @notice Monotonicity: larger input should not produce smaller output (within domain).
    function check_wExp_monotonic(int256 x, int256 y) public {
        vm.assume(x >= -100e18);
        vm.assume(y >= x);
        vm.assume(y <= ExpLib.WEXP_UPPER_BOUND);
        int256 rx = ExpLib.wExp(x);
        int256 ry = ExpLib.wExp(y);
        assert(ry >= rx);
    }
}

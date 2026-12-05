// SPDX-License-Identifier: MIT
pragma solidity =0.8.36;

import {Test} from "forge-std/Test.sol";
import {SettlementQueueLib} from "../../src/libs/SettlementQueueLib.sol";

/// @dev Thin harness so the internal library helper can be called directly.
contract SliceToLtvHarness {
    function sliceToLtv(uint256 debtAssets, uint256 collateralValue, uint256 targetLtv)
        external
        pure
        returns (uint256)
    {
        return SettlementQueueLib.sliceToLtv(debtAssets, collateralValue, targetLtv);
    }
}

/// @notice Reproduces the Halmos counterexample for `SettlementQueueLib.sliceToLtv`.
/// @dev This test is intended to be copied into `lend-markets/test/poc/` and run with:
///      `forge test --match-contract SliceToLtvPoC -vvv`
contract SliceToLtvPoC is Test {
    uint256 internal constant WAD = 1e18;

    SliceToLtvHarness internal h;

    function setUp() public {
        h = new SliceToLtvHarness();
    }

    function test_sliceToLtv_exceedsDebt_forUnderwaterPosition() public {
        // Exact Halmos counterexample:
        //   p_debtAssets_uint256     = 0x02
        //   p_collateralValue_uint256 = 0x01
        //   p_targetLtv_uint256      = 0xde0b6b3a763ffff  (WAD - 1)
        uint256 debtAssets = 2;
        uint256 collateralValue = 1;
        uint256 targetLtv = WAD - 1;

        uint256 slice = h.sliceToLtv(debtAssets, collateralValue, targetLtv);

        emit log_named_uint("debtAssets", debtAssets);
        emit log_named_uint("collateralValue", collateralValue);
        emit log_named_uint("targetLtv", targetLtv);
        emit log_named_uint("sliceToLtv", slice);

        // The raw helper returns a "slice" larger than the entire debt.
        assertGt(slice, debtAssets, "sliceToLtv must not exceed debt for a usable target-LTV slice");
        // Exact value: (2e18 - (1e18 - 1)) / 1 = 1e18 + 1.
        assertEq(slice, 1_000_000_000_000_000_001, "unexpected raw slice");
    }
}

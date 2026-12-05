# Low: `settlementLtv()` exposes an unclamped target-LTV slice larger than the borrower's debt

## Summary

`SettlementQueueLib.sliceToLtv` returns the raw closed-form slice without clamping it to the
borrower's debt. For an underwater position (`debtAssets > collateralValue`) with a target LTV
close to 100%, the returned value can be larger than the entire debt.

The public view `LidoLendMarketController.settlementLtv(address)` returns this raw value directly.
It does not apply the `Math.min(..., debtAssets)` clamp used by the state-changing settlement path.
A caller reading the view can therefore receive a "target-LTV slice" that cannot be repaid or
cancelled because it exceeds the position's debt.

## Affected code

- `lend-markets/src/libs/SettlementQueueLib.sol`
  - `sliceToLtv(uint256 debtAssets, uint256 collateralValue, uint256 targetLtv)`
  - `settlementLtvSlice(...)` returns `sliceToLtv(...)` unclamped.
- `lend-markets/src/controllers/LidoLendMarketController.sol`
  - `settlementLtv(address borrower)` returns `queue.settlementLtvSlice(...)` directly.
  - The state-changing path instead uses `allowedSliceAssets`, which applies
    `Math.min(_settlementLtvSlice(...), debtAssets)`.

## Guarantee that is violated

`ILidoLendMarketController.settlementLtv` is documented as:

> "Borrower's personal post-cut target LTV (WAD) and its target-LTV slice, excluding root policy."

`SettlementQueueLib.sliceToLtv` is documented as:

> "Loan-asset slice that brings a position's LTV down to `targetLtv` (WAD), using oracle-value math
> before the core rounds collateral to token units. Backs both the settlement-LTV slice and the
> root LTV-step rule."

A "target-LTV slice" that is larger than the debt is not a usable slice and cannot bring the
position's LTV to the target. It breaks the stated slice semantics for the view's return value.

## Reproduction

Inputs from the Halmos counterexample:

| Input | Value |
|---|---:|
| `debtAssets` | `2` |
| `collateralValue` | `1` |
| `targetLtv` | `999999999999999999` (`WAD - 1`) |

Call:

```solidity
uint256 slice = SettlementQueueLib.sliceToLtv(2, 1, 1e18 - 1);
```

Expected by the property `slice <= debtAssets`: `slice <= 2`.

Actual: `slice = 1000000000000000001` (`1e18 + 1`), which is much larger than `2`.

> Note: the earlier report quoted `10000000000000000001` (`1e19 + 1`). The exact arithmetic is
> `(2e18 - (1e18 - 1)) / 1 = 1e18 + 1 = 1000000000000000001`. The PoC logs and asserts the exact
> value.

## PoC

Copy `test/poc/SliceToLtvPoC.t.sol` into `lend-markets/test/poc/` and run:

```bash
forge test --match-contract SliceToLtvPoC -vvv
```

```solidity
// SPDX-License-Identifier: MIT
pragma solidity =0.8.36;

import {Test} from "forge-std/Test.sol";
import {SettlementQueueLib} from "../../src/libs/SettlementQueueLib.sol";

contract SliceToLtvHarness {
    function sliceToLtv(uint256 debtAssets, uint256 collateralValue, uint256 targetLtv)
        external
        pure
        returns (uint256)
    {
        return SettlementQueueLib.sliceToLtv(debtAssets, collateralValue, targetLtv);
    }
}

contract SliceToLtvPoC is Test {
    uint256 internal constant WAD = 1e18;
    SliceToLtvHarness internal h;

    function setUp() public {
        h = new SliceToLtvHarness();
    }

    function test_sliceToLtv_exceedsDebt_forUnderwaterPosition() public {
        uint256 debtAssets = 2;
        uint256 collateralValue = 1;
        uint256 targetLtv = WAD - 1;

        uint256 slice = h.sliceToLtv(debtAssets, collateralValue, targetLtv);

        emit log_named_uint("debtAssets", debtAssets);
        emit log_named_uint("collateralValue", collateralValue);
        emit log_named_uint("targetLtv", targetLtv);
        emit log_named_uint("sliceToLtv", slice);

        assertGt(slice, debtAssets, "sliceToLtv exceeds debt");
        assertEq(slice, 1_000_000_000_000_000_001, "unexpected raw slice");
    }
}
```

Expected output includes:

```text
debtAssets: 2
collateralValue: 1
targetLtv: 999999999999999999
sliceToLtv: 1000000000000000001
```

## Severity

**Low** under the program's own definition: *"Contract fails to deliver promised returns, but
doesn't lose value."*

The view promises a target-LTV slice, but returns an unclamped value that exceeds the debt for
this input class. No direct fund loss was found: the state-changing settlement path clamps through
`allowedSliceAssets` and `settlementSlice` treats a slice at least as large as the debt as a full
close. The issue is a broken view guarantee / misleading return value, not a theft or insolvency
path.

## Important caveat

The `lend-markets` repository's own unit tests already document this exact behavior:

- `test_sliceToLtv_collatBelowDebt_canExceedDebt_unclamped`
  asserts that `sliceToLtv(100, 50, 0.5e18)` returns `150`, above the debt.
- The test harness comment says `sliceToLtv` is "clamped to 0 only (callers clamp to debt)."

This strongly suggests the unclamped raw helper is intentional and that the Halmos property
`slice <= debt` was missing the documented precondition. Before submitting, confirm with the
program whether the public `settlementLtv()` view is expected to expose the raw helper or the
clamped allowance. If the view is intended to mirror `allowedSliceAssets`, the fix is to clamp the
view; if the raw helper is intentional, this is likely informational rather than a valid Low.

## Suggested fix

- Clamp in the public view:
  `sliceAssets = Math.min(queue.settlementLtvSlice(...), debtAssets);`
- Or clamp inside `sliceToLtv` and document that callers no longer need to clamp.
- Or document explicitly that `settlementLtv().sliceAssets` is unclamped and may exceed debt for
  underwater positions.

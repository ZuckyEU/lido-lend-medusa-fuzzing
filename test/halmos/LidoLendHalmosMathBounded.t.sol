// SPDX-License-Identifier: MIT
pragma solidity =0.8.36;

import {SymTest} from "halmos-cheatcodes/SymTest.sol";
import {Test} from "forge-std/Test.sol";

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {MathLib, WAD} from "@lido-lend/src/libraries/MathLib.sol";
import {SharesMathLib} from "@lido-lend/src/libraries/SharesMathLib.sol";

import {MarketView, PositionView, SettlementConfig, SettlementSlice} from "../../src/types/SettlementTypes.sol";
import {ORACLE_PRICE_SCALE} from "@lido-lend/src/libraries/ConstantsLib.sol";
import {SettlementQueueLib} from "../../src/libs/SettlementQueueLib.sol";

/// @dev BOUNDED COPY for timeout retries: amounts/shares/totals/collateral/price bounded to < 2**32.
/// @dev Harness exposing internal/pure math for symbolic checking.
contract SettlementMathHarness {
    using SharesMathLib for uint256;

    function sliceToLtv(uint256 debtAssets, uint256 collateralValue, uint256 targetLtv) external pure returns (uint256) {
        return SettlementQueueLib.sliceToLtv(debtAssets, collateralValue, targetLtv);
    }

    function settlementSlice(
        MarketView memory marketView,
        PositionView memory position,
        uint256 sliceAssets,
        uint256 budgetSupplyShares
    ) external pure returns (SettlementSlice memory slice) {
        return SettlementQueueLib.settlementSlice(marketView, position, sliceAssets, budgetSupplyShares);
    }

    function seizedCollateral(MarketView memory marketView, uint256 borrowShares) external pure returns (uint256) {
        // mirror private _seizedCollateral
        if (marketView.price == 0) return 0;
        uint256 cutAssets = borrowShares.toAssetsDown(marketView.totalBorrowAssets, marketView.totalBorrowShares);
        return Math.mulDiv(cutAssets, ORACLE_PRICE_SCALE, marketView.price);
    }

    function strandsDust(
        uint256 collateral,
        uint256 sliceAssets,
        uint256 price,
        uint256 fullCutBelowCollateral
    ) external pure returns (bool, uint256 seized, uint256 remaining) {
        if (price == 0) return (false, 0, collateral);
        seized = Math.mulDiv(sliceAssets, ORACLE_PRICE_SCALE, price);
        remaining = collateral > seized ? collateral - seized : 0;
        return (remaining < fullCutBelowCollateral, seized, remaining);
    }
}

contract LidoLendHalmosMathBoundedTest is SymTest, Test {
    /// @dev Keep products below 2^256 so mulDiv takes its simple 256-bit path. 1e24 is ~1M tokens at 18 decimals.
    uint256 internal constant MAX_MATH = uint256(type(uint32).max); // < 2**32 as requested (weaker proof)

    SettlementMathHarness internal h;

    function setUp() public {
        h = new SettlementMathHarness();
    }

    // --- sliceToLtv ---

    /// @notice sliceToLtv must never return more than the debt (no over-cut).
    function check_sliceToLtv_notMoreThanDebt(uint256 debtAssets, uint256 collateralValue, uint256 targetLtv) public {
        // bound to avoid checked-mul overflow in the implementation (Solidity 0.8 would revert)
        vm.assume(debtAssets <= MAX_MATH);
        vm.assume(collateralValue <= MAX_MATH);
        vm.assume(targetLtv < WAD);

        uint256 slice = h.sliceToLtv(debtAssets, collateralValue, targetLtv);
        assert(slice <= debtAssets);
    }

    /// @notice When already at/below target, slice is zero.
    function check_sliceToLtv_zeroWhenHealthy(uint256 debtAssets, uint256 collateralValue, uint256 targetLtv) public {
        vm.assume(debtAssets <= MAX_MATH);
        vm.assume(collateralValue <= MAX_MATH);
        vm.assume(targetLtv < WAD);
        // debtAssets * WAD <= targetLtv * collateralValue  (LTV <= target)
        vm.assume(debtAssets * WAD <= targetLtv * collateralValue);

        uint256 slice = h.sliceToLtv(debtAssets, collateralValue, targetLtv);
        assert(slice == 0);
    }

    /// @notice The settlement path cancels `slice` debt and seizes `slice` worth of collateral, so the post-cut
    ///         LTV must be computed against BOTH reduced sides. This test mirrors that path.
    /// @dev Only solvent positions are in scope: underwater positions are clamped to full debt by
    ///      `allowedSliceAssets` before `settlementSlice`, so the raw helper's equal-value cut does not apply.
    ///      Note: because `sliceToLtv` floors, this exact-reach property can fail by a small rounding amount.
    ///      The upstream unit test `testFuzz_sliceToLtv_matchesRecompute_andNoOvershoot` documents that floor
    ///      division leaves post-cut LTV >= target (no overshoot below target).
    function check_sliceToLtv_reachesTarget(uint256 debtAssets, uint256 collateralValue, uint256 targetLtv) public {
        vm.assume(debtAssets <= MAX_MATH);
        vm.assume(collateralValue > 0 && collateralValue <= MAX_MATH);
        vm.assume(targetLtv < WAD);
        vm.assume(debtAssets <= collateralValue); // solvent position (LTV <= 100%)
        vm.assume(debtAssets * WAD > targetLtv * collateralValue); // above target

        uint256 slice = h.sliceToLtv(debtAssets, collateralValue, targetLtv);
        uint256 remainingDebt = debtAssets - slice;
        uint256 remainingCollateral = collateralValue - slice;
        // Real settlement: (debt - slice) / (collateral - slice) <= targetLtv.
        assert(remainingDebt * WAD <= targetLtv * remainingCollateral);
    }

    /// @notice targetLtv >= WAD must return 0 (guarded).
    function check_sliceToLtv_zeroWhenTargetWadOrMore(uint256 debtAssets, uint256 collateralValue, uint256 targetLtv) public {
        vm.assume(targetLtv >= WAD);
        uint256 slice = h.sliceToLtv(debtAssets, collateralValue, targetLtv);
        assert(slice == 0);
    }

    // --- SharesMathLib rounding (Morpho-style virtual shares) ---

    /// @notice Converting assets->shares down then shares->assets down should not create assets (no free assets).
    function check_sharesRoundTrip_noFreeAssets(
        uint256 assets,
        uint256 totalAssets,
        uint256 totalShares
    ) public {
        vm.assume(assets <= MAX_MATH);
        vm.assume(totalAssets <= MAX_MATH);
        vm.assume(totalShares <= MAX_MATH);

        uint256 shares = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        uint256 assetsBack = SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        assert(assetsBack <= assets);
    }

    /// @notice Borrow-side: assets->shares up (borrower gets debt shares) then shares->assets down (debt value) should
    /// not understate debt below the borrowed assets. I.e. debtAssets(sharesUp(assets)) >= assets when rounded as protocol does.
    function check_borrowRoundTrip_noDebtUnderstatement(
        uint256 assets,
        uint256 totalAssets,
        uint256 totalShares
    ) public {
        vm.assume(assets > 0 && assets <= MAX_MATH);
        vm.assume(totalAssets <= MAX_MATH);
        vm.assume(totalShares <= MAX_MATH);
        // avoid zero-share mint edge where sharesUp returns 0? sharesUp uses mulDivUp so >=1 when assets>0
        uint256 shares = SharesMathLib.toSharesUp(assets, totalAssets, totalShares);
        uint256 assetsDown = SharesMathLib.toAssetsDown(shares, totalAssets, totalShares);
        // borrower minted `shares` for `assets`; the debt value of those shares (rounded down, as used for max borrow checks)
        // should not be less than assets-? Actually debt accounting uses toAssetsUp for what borrower owes.
        uint256 assetsUp = SharesMathLib.toAssetsUp(shares, totalAssets, totalShares);
        assert(assetsUp >= assets);
        // and down should not exceed up
        assert(assetsDown <= assetsUp);
    }

    /// @notice Supply-side: supplying assets mints sharesDown; redeeming those shares gives assetsDown <= supplied assets.
    function check_supplyRoundTrip_noFreeWithdraw(
        uint256 assets,
        uint256 totalAssets,
        uint256 totalShares
    ) public {
        vm.assume(assets <= MAX_MATH);
        vm.assume(totalAssets <= MAX_MATH);
        vm.assume(totalShares <= MAX_MATH);

        uint256 sharesMinted = SharesMathLib.toSharesDown(assets, totalAssets, totalShares);
        uint256 assetsRedeemable = SharesMathLib.toAssetsDown(sharesMinted, totalAssets, totalShares);
        assert(assetsRedeemable <= assets);
    }

    // --- settlementSlice / seize math ---

    /// @notice settlementSlice must not return borrowShares greater than position borrowShares.
    function check_settlementSlice_borrowSharesBounded(
        uint256 totalBorrowAssets,
        uint256 totalBorrowShares,
        uint256 totalSupplyAssets,
        uint256 totalSupplyShares,
        uint256 borrowSharesPos,
        uint256 collateral,
        uint256 price,
        uint256 sliceAssets,
        uint256 budgetSupplyShares
    ) public {
        vm.assume(totalBorrowShares > 0 && totalBorrowShares <= MAX_MATH);
        vm.assume(totalBorrowAssets <= MAX_MATH);
        vm.assume(totalSupplyShares > 0 && totalSupplyShares <= MAX_MATH);
        vm.assume(totalSupplyAssets <= MAX_MATH);
        vm.assume(borrowSharesPos <= MAX_MATH);
        vm.assume(collateral <= MAX_MATH);
        vm.assume(price > 0 && price <= MAX_MATH);
        vm.assume(sliceAssets <= MAX_MATH);
        vm.assume(budgetSupplyShares <= MAX_MATH);

        MarketView memory mv = MarketView({
            lltv: 0,
            price: price,
            totalSupplyAssets: totalSupplyAssets,
            totalSupplyShares: totalSupplyShares,
            totalBorrowAssets: totalBorrowAssets,
            totalBorrowShares: totalBorrowShares
        });
        PositionView memory pos = PositionView({borrowShares: borrowSharesPos, collateral: collateral});

        SettlementSlice memory s = h.settlementSlice(mv, pos, sliceAssets, budgetSupplyShares);
        assert(s.borrowShares <= borrowSharesPos);
        assert(s.remainingBorrowShares == borrowSharesPos - s.borrowShares);
    }

    /// @notice A nonzero returned cut must seize at least 1 collateral unit (matches code's guard).
    function check_settlementSlice_nonzeroCutSeizesCollateral(
        uint256 totalBorrowAssets,
        uint256 totalBorrowShares,
        uint256 totalSupplyAssets,
        uint256 totalSupplyShares,
        uint256 borrowSharesPos,
        uint256 collateral,
        uint256 price,
        uint256 sliceAssets,
        uint256 budgetSupplyShares
    ) public {
        vm.assume(totalBorrowShares > 0 && totalBorrowShares <= MAX_MATH);
        vm.assume(totalBorrowAssets <= MAX_MATH);
        vm.assume(totalSupplyShares > 0 && totalSupplyShares <= MAX_MATH);
        vm.assume(totalSupplyAssets <= MAX_MATH);
        vm.assume(borrowSharesPos > 0 && borrowSharesPos <= MAX_MATH);
        vm.assume(collateral <= MAX_MATH);
        vm.assume(price > 0 && price <= MAX_MATH);
        vm.assume(sliceAssets > 0 && sliceAssets <= MAX_MATH);
        vm.assume(budgetSupplyShares <= MAX_MATH);

        MarketView memory mv = MarketView({
            lltv: 0,
            price: price,
            totalSupplyAssets: totalSupplyAssets,
            totalSupplyShares: totalSupplyShares,
            totalBorrowAssets: totalBorrowAssets,
            totalBorrowShares: totalBorrowShares
        });
        PositionView memory pos = PositionView({borrowShares: borrowSharesPos, collateral: collateral});

        SettlementSlice memory s = h.settlementSlice(mv, pos, sliceAssets, budgetSupplyShares);
        if (s.borrowShares != 0) {
            uint256 seized = h.seizedCollateral(mv, s.borrowShares);
            assert(seized > 0);
        }
    }

    // --- dust/strands math (boundary) ---

    /// @notice Dust classification should be monotonic in sliceAssets: larger slice cannot make remaining collateral larger.
    function check_strandsDust_monotonic(
        uint256 collateral,
        uint256 sliceA,
        uint256 sliceB,
        uint256 price,
        uint256 fullCutBelowCollateral
    ) public {
        vm.assume(price > 0 && price <= MAX_MATH);
        vm.assume(collateral <= MAX_MATH);
        vm.assume(sliceA <= MAX_MATH);
        vm.assume(sliceB <= MAX_MATH);
        vm.assume(fullCutBelowCollateral <= MAX_MATH);
        vm.assume(sliceA <= sliceB);

        (, uint256 seizedA, uint256 remA) = h.strandsDust(collateral, sliceA, price, fullCutBelowCollateral);
        (, uint256 seizedB, uint256 remB) = h.strandsDust(collateral, sliceB, price, fullCutBelowCollateral);
        // larger slice => seized >= (floor mulDiv monotonic) => remaining <=
        assert(seizedB >= seizedA);
        assert(remB <= remA);
    }

    /// @notice If dust is stranded, remaining is below threshold (definition sanity) and seized is nonzero unless threshold is 0.
    function check_strandsDust_definition(
        uint256 collateral,
        uint256 sliceAssets,
        uint256 price,
        uint256 fullCutBelowCollateral
    ) public {
        vm.assume(price > 0 && price <= MAX_MATH);
        vm.assume(collateral <= MAX_MATH);
        vm.assume(sliceAssets <= MAX_MATH);
        vm.assume(fullCutBelowCollateral <= MAX_MATH);

        (bool dust, uint256 seized, uint256 remaining) = h.strandsDust(collateral, sliceAssets, price, fullCutBelowCollateral);
        if (dust) {
            assert(remaining < fullCutBelowCollateral);
        } else {
            assert(remaining >= fullCutBelowCollateral);
        }
        // seized collateral never exceeds collateral after saturating sub
        assert(remaining == (collateral > seized ? collateral - seized : 0));
    }
}


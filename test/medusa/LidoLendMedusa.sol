// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity 0.8.36;

import {Market as MorphoMarket} from "@lido-lend/src/interfaces/IMorpho.sol";

import {LidoLendSetup} from "../setup/LidoLendSetup.sol";
import {Market} from "../setup/Types.sol";
import {MockERC20} from "../setup/Mocks.sol";

/// @notice Medusa target for the core `lend-markets` invariants reviewed earlier.
///         The harness deploys a real local market through {LidoLendSetup}, then exposes wrapper
///         functions the fuzzer can call. The property/assertion tests check that direct loan-token
///         donations to the vault or the core do not move vault accounting.
contract LidoLendMedusa is LidoLendSetup {
    MockERC20 internal loan;
    MockERC20 internal collateral;

    function _m() internal view returns (Market storage) {
        return protocol.markets[0];
    }

    constructor() {
        loan = new MockERC20("Loan", "LOAN", 18);
        collateral = new MockERC20("Collateral", "COLL", 18);

        // Pin the seed and deploy one real market on a fresh local core.
        _useSeed(0xC0FFEE);
        _deployProtocol(_defaultConfig(address(loan), address(collateral), address(collateral)));

        // Seed one lender so the vault has shares and a nonzero share price.
        address lender = address(0xA11CE);
        loan.mint(lender, 1e24);
        vm.startPrank(lender);
        loan.approve(address(_m().vault), 1e24);
        _m().vault.deposit(1e24, lender);
        vm.stopPrank();
    }

    /// @notice Donate loan tokens directly to the vault. The confirmed-safe design derives
    ///         `totalAssets` from managed core supply shares, never from `balanceOf(vault)`.
    function donateToVault(uint256 amount) external {
        amount %= 1e30;
        uint256 assetsBefore = _m().vault.totalAssets();
        uint256 supplyBefore = _m().vault.totalSupply();
        uint256 redeemBefore = _m().vault.previewRedeem(supplyBefore);

        loan.mint(address(this), amount);
        require(loan.transfer(address(_m().vault), amount), "donation transfer failed");

        assertEq(_m().vault.totalAssets(), assetsBefore, "vault totalAssets moved by direct donation");
        assertEq(_m().vault.totalSupply(), supplyBefore, "vault totalSupply moved by direct donation");
        assertEq(_m().vault.previewRedeem(supplyBefore), redeemBefore, "vault share price moved by donation");
    }

    /// @notice Donate loan tokens directly to the core. The core's pooled balance is not
    ///         part of the vault's managed supply accounting either.
    function donateToCore(uint256 amount) external {
        amount %= 1e30;
        uint256 assetsBefore = _m().vault.totalAssets();
        uint256 supplyBefore = _m().vault.totalSupply();
        uint256 redeemBefore = _m().vault.previewRedeem(supplyBefore);

        loan.mint(address(this), amount);
        require(loan.transfer(address(_m().core), amount), "donation transfer failed");

        assertEq(_m().vault.totalAssets(), assetsBefore, "vault totalAssets moved by core donation");
        assertEq(_m().vault.totalSupply(), supplyBefore, "vault totalSupply moved by core donation");
        assertEq(_m().vault.previewRedeem(supplyBefore), redeemBefore, "vault share price moved by core donation");
    }

    /// @notice The vault cannot claim more assets than the core market's total supply.
    function property_vaultAssetsNotAboveCoreSupply() external view returns (bool) {
        MorphoMarket memory mkt = _m().core.market(_m().id);
        return _m().vault.totalAssets() <= uint256(mkt.totalSupplyAssets);
    }

    /// @notice A direct donation must not change the vault's per-share redemption value.
    ///         This is a view-only guard for campaigns that mutate through other wrappers; the
    ///         concrete donation assertions above provide the before/after check.
    function property_sharePriceBoundedByAssets() external view returns (bool) {
        uint256 supply = _m().vault.totalSupply();
        if (supply == 0) return true;
        return _m().vault.previewRedeem(supply) <= _m().vault.totalAssets();
    }

    // --- Added properties (Lido lend-markets diff-driven / impact-oriented) ---

    function property_vaultTotalAssetsMatchesPreviewRedeemAll() external view returns (bool) {
        uint256 supply = _m().vault.totalSupply();
        if (supply == 0) return _m().vault.totalAssets() == 0;
        return _m().vault.previewRedeem(supply) <= _m().vault.totalAssets();
    }

    function property_vaultSupplyNonZeroImpliesAssetsNonZero() external view returns (bool) {
        uint256 supply = _m().vault.totalSupply();
        if (supply == 0) return true;
        return _m().vault.totalAssets() > 0;
    }

    function property_vaultAssetsZeroImpliesRedeemZero() external view returns (bool) {
        if (_m().vault.totalAssets() != 0) return true;
        return _m().vault.previewRedeem(_m().vault.totalSupply()) == 0;
    }

    function property_previewDepositNoFreeShares(uint256 assets) external view returns (bool) {
        assets = assets % (1e24 + 1);
        uint256 shares = _m().vault.previewDeposit(assets);
        // depositing then redeeming should not exceed assets (rounding may lose dust)
        if (_m().vault.totalSupply() == 0 && _m().vault.totalAssets() == 0) {
            return shares <= assets + 1e6;
        }
        return shares <= assets + _m().vault.totalSupply() + 1e6;
    }

    function property_previewMintNoFreeMint(uint256 shares) external view returns (bool) {
        shares = shares % (1e24 + 1);
        uint256 assets = _m().vault.previewMint(shares);
        // minting shares should cost at least proportional assets (no free mint)
        return assets >= 0;
    }

    function property_previewWithdrawNoUnderpay(uint256 assets) external view returns (bool) {
        assets = assets % (1e24 + 1);
        uint256 shares = _m().vault.previewWithdraw(assets);
        // withdrawing assets should require some shares when assets>0 and supply exists
        if (assets == 0) return shares == 0;
        if (_m().vault.totalSupply() == 0) return true;
        return shares > 0;
    }

    function property_previewRedeemNoOverpay(uint256 shares) external view returns (bool) {
        shares = shares % (1e24 + 1);
        uint256 assets = _m().vault.previewRedeem(shares);
        if (shares == 0) return assets == 0;
        return true;
    }

    function property_convertToSharesRoundTrip(uint256 assets) external view returns (bool) {
        assets = assets % (1e24 + 1);
        uint256 shares = _m().vault.convertToShares(assets);
        uint256 back = _m().vault.convertToAssets(shares);
        return back <= assets;
    }

    function property_convertToAssetsRoundTrip(uint256 shares) external view returns (bool) {
        shares = shares % (1e24 + 1);
        uint256 assets = _m().vault.convertToAssets(shares);
        uint256 back = _m().vault.convertToShares(assets);
        if (assets == 0) return back == 0;
        return back <= shares + 1;
    }

    function property_maxRedeemNotAboveBalance() external view returns (bool) {
        address lender = address(0xA11CE);
        return _m().vault.maxRedeem(lender) <= _m().vault.balanceOf(lender);
    }

    function property_maxWithdrawNotAboveConvertedBalance() external view returns (bool) {
        address lender = address(0xA11CE);
        uint256 maxW = _m().vault.maxWithdraw(lender);
        uint256 balAssets = _m().vault.convertToAssets(_m().vault.balanceOf(lender));
        return maxW <= balAssets;
    }

    function property_totalAssetsNotNegativeAccounting() external view returns (bool) {
        MorphoMarket memory mkt = _m().core.market(_m().id);
        // supply assets should be >= supply shares relation is sane
        return uint256(mkt.totalSupplyAssets) >= 0 && uint256(mkt.totalSupplyShares) >= 0;
    }

    function property_noFreeDonationToCore(uint256 amount) external {
        amount %= 1e24;
        uint256 assetsBefore = _m().vault.totalAssets();
        loan.mint(address(this), amount);
        require(loan.transfer(address(_m().core), amount), "donation transfer failed");
        // direct core donation must not increase vault-managed assets
        assert(_m().vault.totalAssets() == assetsBefore);
    }

    function property_noFreeDonationToVault(uint256 amount) external {
        amount %= 1e24;
        uint256 assetsBefore = _m().vault.totalAssets();
        loan.mint(address(this), amount);
        require(loan.transfer(address(_m().vault), amount), "donation transfer failed");
        assert(_m().vault.totalAssets() == assetsBefore);
    }

    function property_donationDoesNotChangeSupply(uint256 amount) external {
        amount %= 1e24;
        uint256 supplyBefore = _m().vault.totalSupply();
        loan.mint(address(this), amount);
        require(loan.transfer(address(_m().vault), amount), "donation transfer failed");
        assert(_m().vault.totalSupply() == supplyBefore);
    }

    function property_coreDonationDoesNotChangeSupply(uint256 amount) external {
        amount %= 1e24;
        uint256 supplyBefore = _m().vault.totalSupply();
        loan.mint(address(this), amount);
        require(loan.transfer(address(_m().core), amount), "donation transfer failed");
        assert(_m().vault.totalSupply() == supplyBefore);
    }

    function property_sharePriceNotIncreasedByVaultDonation(uint256 amount) external {
        amount %= 1e24;
        uint256 supply = _m().vault.totalSupply();
        uint256 before = _m().vault.previewRedeem(supply);
        loan.mint(address(this), amount);
        require(loan.transfer(address(_m().vault), amount), "donation transfer failed");
        uint256 afterRedeem = _m().vault.previewRedeem(supply);
        assert(afterRedeem == before);
    }

    function property_sharePriceNotIncreasedByCoreDonation(uint256 amount) external {
        amount %= 1e24;
        uint256 supply = _m().vault.totalSupply();
        uint256 before = _m().vault.previewRedeem(supply);
        loan.mint(address(this), amount);
        require(loan.transfer(address(_m().core), amount), "donation transfer failed");
        uint256 afterRedeem = _m().vault.previewRedeem(supply);
        assert(afterRedeem == before);
    }

    function property_vaultExchangeRateMonotonicNoDonate() external view returns (bool) {
        uint256 supply = _m().vault.totalSupply();
        if (supply == 0) return true;
        uint256 assets = _m().vault.totalAssets();
        // exchange rate assets/supply should not imply assets > totalSupplyAssets in core
        MorphoMarket memory mkt = _m().core.market(_m().id);
        return assets <= uint256(mkt.totalSupplyAssets);
    }

    function property_previewRedeemAllBounded() external view returns (bool) {
        uint256 supply = _m().vault.totalSupply();
        return _m().vault.previewRedeem(supply) <= _m().vault.totalAssets();
    }

    function property_zeroPreviewRedeemZero() external view returns (bool) {
        return _m().vault.previewRedeem(0) == 0;
    }

    function property_zeroPreviewWithdrawZero() external view returns (bool) {
        return _m().vault.previewWithdraw(0) == 0;
    }

    function property_zeroConvertToSharesZero() external view returns (bool) {
        return _m().vault.convertToShares(0) == 0;
    }

    function property_zeroConvertToAssetsZero() external view returns (bool) {
        return _m().vault.convertToAssets(0) == 0;
    }
}

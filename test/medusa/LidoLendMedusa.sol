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
}

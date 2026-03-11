// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";

/**
 * @title PaymentGateway
 * @notice Accepts payments in WETH and USDT via a single pay() function.
 * @dev Production-ready contract with reentrancy protection, pause functionality, and owner withdrawal.
 */
contract PaymentGateway is Ownable, ReentrancyGuard, Pausable {
    using SafeERC20 for IERC20;

    // ─── Types ────────────────────────────────────────────────────────────────

    struct Payment {
        uint256 id;
        address payer;
        string name;
        address token; // ERC-20 contract address (WETH or USDT)
        uint256 amount;
        uint256 timestamp;
    }

    // ─── State ────────────────────────────────────────────────────────────────

    /// @notice WETH token contract on Sepolia (0xfFf9976782d46CC05630D1f6eBAb18b2324d6B14)
    IERC20 public immutable weth;

    /// @notice USDT token contract on Sepolia (0x7169D38820dfd117C3FA1f22a697dBA58d90BA06)
    IERC20 public immutable usdt;

    /// @notice Auto-incrementing payment counter (starts at 1)
    uint256 private _nextPaymentId;

    /// @notice Payment record lookup by id
    mapping(uint256 => Payment) public payments;

    // ─── Events ───────────────────────────────────────────────────────────────

    /**
     * @notice Emitted on every successful payment.
     * @param id      Unique sequential payment identifier.
     * @param payer   Wallet address of the payer.
     * @param name    Human-readable label supplied by the payer.
     * @param token   ERC-20 contract address — WETH or USDT.
     * @param amount  Value in the token's native units (18 decimals for WETH, 6 for USDT).
     */
    event PaymentReceived(
        uint256 indexed id,
        address indexed payer,
        string name,
        address indexed token,
        uint256 amount,
        uint256 timestamp
    );

    event TokenWithdrawn(
        address indexed token,
        address indexed to,
        uint256 amount
    );

    // ─── Errors ───────────────────────────────────────────────────────────────

    error ZeroAmount();
    error EmptyName();
    error ZeroAddress();
    error NothingToWithdraw();
    error UnsupportedToken(address token);
    error IdAlreadyExists(uint256 id);
    error ZeroId();

    // ─── Constructor ──────────────────────────────────────────────────────────

    /**
     * @param _weth  WETH token address on Sepolia (0xfFf9976782d46CC05630D1f6eBAb18b2324d6B14)
     * @param _usdt  USDT token address on Sepolia (0x7169D38820dfd117C3FA1f22a697dBA58d90BA06)
     */
    constructor(address _weth, address _usdt) Ownable(msg.sender) {
        if (_weth == address(0)) revert ZeroAddress();
        if (_usdt == address(0)) revert ZeroAddress();
        weth = IERC20(_weth);
        usdt = IERC20(_usdt);
        _nextPaymentId = 1;
    }

    // ─── Payment Function ─────────────────────────────────────────────────────

    /**
     * @notice Pay with either WETH or USDT.
     * @dev    Caller must approve this contract for `amount` of the chosen token before calling.
     * @param name    A label for this payment (e.g. order ID, user name).
     * @param token   Token contract address — must be WETH or USDT.
     * @param amount  Amount in the token's native units (WETH: 18 decimals, USDT: 6 decimals).
     */
    function pay(
        uint256 id,
        string calldata name,
        address token,
        uint256 amount
    ) external nonReentrant whenNotPaused {
        // Checks
        if (id == 0) revert ZeroId();
        if (bytes(name).length == 0) revert EmptyName();
        if (amount == 0) revert ZeroAmount();
        if (token != address(weth) && token != address(usdt))
            revert UnsupportedToken(token);

        // Prevent duplicate IDs — check the stored payment's payer is zero address (unset)
        if (payments[id].payer != address(0)) revert IdAlreadyExists(id);

        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);

        payments[id] = Payment({
            id: id,
            payer: msg.sender,
            name: name,
            token: token,
            amount: amount,
            timestamp: block.timestamp
        });

        emit PaymentReceived(
            id,
            msg.sender,
            name,
            token,
            amount,
            block.timestamp
        );
    }

    // ─── View Functions ───────────────────────────────────────────────────────

    /// @notice Returns the next payment id that will be assigned.
    function nextPaymentId() external view returns (uint256) {
        return _nextPaymentId;
    }

    /// @notice Convenience: retrieve multiple payment records in one call.
    function getPayments(
        uint256[] calldata ids
    ) external view returns (Payment[] memory result) {
        result = new Payment[](ids.length);
        for (uint256 i; i < ids.length; ++i) {
            result[i] = payments[ids[i]];
        }
    }

    /// @notice Current WETH balance held by this contract.
    function wethBalance() external view returns (uint256) {
        return weth.balanceOf(address(this));
    }

    /// @notice Current USDT balance held by this contract.
    function usdtBalance() external view returns (uint256) {
        return usdt.balanceOf(address(this));
    }

    // ─── Owner Functions ──────────────────────────────────────────────────────

    /// @notice Withdraw full balance of a supported token (WETH or USDT) to `to`.
    function withdraw(
        address token,
        address to,
        uint256 amount
    ) external onlyOwner nonReentrant {
        if (to == address(0)) revert ZeroAddress();
        if (token != address(weth) && token != address(usdt))
            revert UnsupportedToken(token);

        uint256 bal = IERC20(token).balanceOf(address(this));
        if (bal == 0) revert NothingToWithdraw();

        require(bal >= amount, "Amount Exceeded!");

        IERC20(token).safeTransfer(to, amount);
        emit TokenWithdrawn(token, to, amount);
    }

    /// @notice Pause / unpause all payments.
    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    // ─── Safety ───────────────────────────────────────────────────────────────

    /// @dev Reject any accidental native ETH transfers — this contract uses WETH only.
    receive() external payable {
        revert("Native ETH not accepted. Use pay() with WETH");
    }

    fallback() external payable {
        revert("Native ETH not accepted. Use pay() with WETH");
    }
}

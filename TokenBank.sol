// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {IERC1363Receiver} from "./MyToken.sol";

/// @notice 存款银行：接收受信任 Token 的存款，并记录每个用户的存款账本
/// @dev 同时支持两种存款方式：
///      1) ERC1363 回调：token.transferAndCall(bank, amount) -> onTransferReceived()
///      2) 传统授权：token.approve(bank, amount) -> bank.deposit(amount)
///      两种路径都会写同一份账本、发同一个 Deposit 事件；取款统一用 withdraw(amount)。
contract TokenBank is IERC1363Receiver {
    // 用户地址 => 存款金额（银行内部账本，查询用 balanceOf / balance）
    mapping(address => uint256) private _balances;

    // 银行总存款（便于前端展示，也可省略）
    uint256 public totalDeposits;

    event Deposit(address indexed from, uint256 amount);
    event Withdraw(address indexed to, uint256 amount);

    /// @notice 构造时绑定唯一受信任的支付 Token
    IERC1363Like public immutable TRUSTED_TOKEN;

    constructor(address token) {
        require(token != address(0), "TokenBank: zero token");
        TRUSTED_TOKEN = IERC1363Like(token);
    }

    /*//////////////////////////////////////////////////////////////
                        存款方式一：ERC1363 回调（无需 approve）
    //////////////////////////////////////////////////////////////*/

    /// @notice MyToken.transferAndCall(bank, amount) 转账完成后自动回调这里，完成「存入」
    /// @dev msg.sender 必须是受信任 Token，防止外部伪造存款记录
    function onTransferReceived(
        address, /* operator */
        address from, /* 存款人 */
        uint256 value,
        bytes calldata /* data */
    ) external override returns (bytes4) {
        require(msg.sender == address(TRUSTED_TOKEN), "TokenBank: only trusted token");
        _credit(from, value);
        return this.onTransferReceived.selector; // 0x88a7ca5c，MyToken 会校验该 magic value
    }

    /*//////////////////////////////////////////////////////////////
                     存款方式二：approve + deposit（传统方式）
    //////////////////////////////////////////////////////////////*/

    /// @notice 先 token.approve(bank, amount)，再调用本函数把 Token 划入银行并记账
    function deposit(uint256 amount) external {
        require(amount > 0, "TokenBank: zero amount");
        require(
            TRUSTED_TOKEN.transferFrom(msg.sender, address(this), amount),
            "TokenBank: transferFrom failed"
        );
        _credit(msg.sender, amount);
    }

    /*//////////////////////////////////////////////////////////////
                                  取款
    //////////////////////////////////////////////////////////////*/

    /// @notice 取回自己在银行的存款；采用 CEI（先改账本、再发事件、最后外部转账）防重入
    function withdraw(uint256 amount) external {
        require(amount > 0, "TokenBank: zero amount");
        uint256 bal = _balances[msg.sender];
        require(bal >= amount, "TokenBank: insufficient balance");

        _balances[msg.sender] = bal - amount;
        totalDeposits -= amount;
        emit Withdraw(msg.sender, amount);

        require(TRUSTED_TOKEN.transfer(msg.sender, amount), "TokenBank: transfer failed");
    }

    /*//////////////////////////////////////////////////////////////
                                  查询
    //////////////////////////////////////////////////////////////*/

    /// @notice 查询任意用户的存款金额
    function balanceOf(address account) external view returns (uint256) {
        return _balances[account];
    }

    /// @notice 查询当前调用者自己的存款金额
    function balance() external view returns (uint256) {
        return _balances[msg.sender];
    }

    /// @dev 两条存款路径共用的记账逻辑
    function _credit(address from, uint256 amount) internal {
        require(amount > 0, "TokenBank: zero amount");
        _balances[from] += amount;
        totalDeposits += amount;
        emit Deposit(from, amount);
    }
}

/// @notice 银行用到的最小 Token 接口
interface IERC1363Like {
    function transfer(address to, uint256 value) external returns (bool);
    function transferFrom(address from, address to, uint256 value) external returns (bool);
}

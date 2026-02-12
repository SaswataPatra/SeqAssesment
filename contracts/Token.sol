pragma solidity 0.7.0;
 
import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //  
  // ------------------------------------------ //

  // Additional state variables
  mapping(address => mapping(address => uint256)) private _allowances;
  mapping(address => uint256) private _dividends;
  address[] private _holders;
  mapping(address => uint256) private _holderIndex; // 1-based index, 0 means not in list

  // IERC20

  function allowance(address owner, address spender) external view override returns (uint256) {
    return _allowances[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    _transfer(msg.sender, to, value);
    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    _allowances[msg.sender][spender] = value;
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    require(_allowances[from][msg.sender] >= value, "Insufficient allowance");
    _allowances[from][msg.sender] = _allowances[from][msg.sender].sub(value);
    _transfer(from, to, value);
    return true;
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "Must send ETH to mint");
    
    _addHolder(msg.sender);
    balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
    totalSupply = totalSupply.add(msg.value);
  }

  function burn(address payable dest) external override {
    uint256 amount = balanceOf[msg.sender];
    require(amount > 0, "No tokens to burn");
    
    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(amount);
    _removeHolder(msg.sender);
    
    dest.transfer(amount);
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return _holders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index == 0 || index > _holders.length) {
      return address(0);
    }
    return _holders[index - 1]; // Convert 1-based to 0-based
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "Must send ETH as dividend");
    require(totalSupply > 0, "No tokens in circulation");
    
    // Distribute dividend proportionally to all current holders
    for (uint256 i = 0; i < _holders.length; i++) {
      address holder = _holders[i];
      uint256 holderBalance = balanceOf[holder];
      if (holderBalance > 0) {
        uint256 holderDividend = msg.value.mul(holderBalance).div(totalSupply);
        _dividends[holder] = _dividends[holder].add(holderDividend);
      }
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return _dividends[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amount = _dividends[msg.sender];
    require(amount > 0, "No dividend to withdraw");
    
    _dividends[msg.sender] = 0;
    dest.transfer(amount);
  }

  // Internal helper functions

  function _transfer(address from, address to, uint256 value) internal {
    require(balanceOf[from] >= value, "Insufficient balance");
    
    balanceOf[from] = balanceOf[from].sub(value);
    balanceOf[to] = balanceOf[to].add(value);
    
    // Update holder list
    if (balanceOf[from] == 0) {
      _removeHolder(from);
    }
    if (value > 0) {
      _addHolder(to);
    }
  }

  function _addHolder(address holder) internal {
    if (_holderIndex[holder] == 0) {
      _holders.push(holder);
      _holderIndex[holder] = _holders.length; // 1-based index
    }
  }

  function _removeHolder(address holder) internal {
    uint256 index = _holderIndex[holder];
    if (index > 0 && balanceOf[holder] == 0) {
      // Move the last holder to the position of the removed holder
      uint256 lastIndex = _holders.length;
      if (index != lastIndex) {
        address lastHolder = _holders[lastIndex - 1];
        _holders[index - 1] = lastHolder;
        _holderIndex[lastHolder] = index;
      }
      _holders.pop();
      _holderIndex[holder] = 0;
    }
  }
}
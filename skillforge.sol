// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

interface IRewardToken {
    function mint(address to, uint256 amount) external;
    function owner() external view returns (address);
}

library SkillLib {
    function minutesToTokenAmount(uint256 minutes_, uint8 decimals) internal pure returns (uint256) {
        return minutes_ * (10 ** uint256(decimals));
    }
    function clamp(uint256 x, uint256 min, uint256 max) internal pure returns (uint256) {
        if (x < min) return min;
        if (x > max) return max;
        return x;
    }
}

contract SkillToken {
    string public name = "SkillToken";
    string public symbol = "SKL";
    uint8 public constant decimals = 18;
    uint256 private _totalSupply;
    address private _owner;
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    mapping(address => bool) private _minters;
    event Transfer(address indexed from, address indexed to, uint256 amount);
    event Approval(address indexed owner, address indexed spender, uint256 amount);
    event MinterToggled(address indexed account, bool enabled);
    modifier onlyOwner() {
        require(msg.sender == _owner, "SkillToken: owner only");
        _;
    }
    modifier onlyMinter() {
        require(_minters[msg.sender], "SkillToken: minter only");
        _;
    }
    constructor() {
        _owner = msg.sender;
    }
    function owner() external view returns (address) {
        return _owner;
    }
    function toggleMinter(address account, bool enabled) external onlyOwner {
        _minters[account] = enabled;
        emit MinterToggled(account, enabled);
    }
    function isMinter(address account) external view returns (bool) {
        return _minters[account];
    }
    function totalSupply() external view returns (uint256) {
        return _totalSupply;
    }
    function balanceOf(address who) external view returns (uint256) {
        return _balances[who];
    }
    function transfer(address to, uint256 amount) external returns (bool) {
        require(to != address(0), "SkillToken: to=0");
        require(_balances[msg.sender] >= amount, "SkillToken: low balance");
        _balances[msg.sender] -= amount;
        _balances[to] += amount;
        emit Transfer(msg.sender, to, amount);
        return true;
    }
    function approve(address spender, uint256 amount) external returns (bool) {
        require(spender != address(0), "SkillToken: spender=0");
        _allowances[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }
    function allowance(address owner_, address spender) external view returns (uint256) {
        return _allowances[owner_][spender];
    }
    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        require(to != address(0), "SkillToken: to=0");
        require(_balances[from] >= amount, "SkillToken: low balance");
        require(_allowances[from][msg.sender] >= amount, "SkillToken: allowance");
        _allowances[from][msg.sender] -= amount;
        _balances[from] -= amount;
        _balances[to] += amount;
        emit Transfer(from, to, amount);
        return true;
    }
    function mint(address to, uint256 amount) external onlyMinter {
        require(to != address(0), "SkillToken: to=0");
        _totalSupply += amount;
        _balances[to] += amount;
        emit Transfer(address(0), to, amount);
    }
}

abstract contract BaseModule {
    using SkillLib for uint256;
    address public manager;
    string public moduleName;
    struct ModuleSession {
        uint256 duration;
        uint256 timestamp;
    }
    mapping(address => ModuleSession[]) internal _moduleSessions;
    event ModuleFunded(address indexed sender, uint256 amount);
    event ModuleRewarded(address indexed user, uint256 tokenAmount, uint256 ethAmount);
    event SessionRecorded(address indexed user, uint256 duration, uint256 timestamp);
    modifier onlyManager() {
        require(msg.sender == manager, "BaseModule: manager only");
        _;
    }
    constructor(address manager_, string memory name_) {
        require(manager_ != address(0), "BaseModule: manager=0");
        manager = manager_;
        moduleName = name_;
    }
    function completeTask(address user, uint256 durationMinutes, bytes calldata data) external virtual;
    receive() external payable {
        emit ModuleFunded(msg.sender, msg.value);
    }
    fallback() external payable {
        emit ModuleFunded(msg.sender, msg.value);
    }
    function _recordSession(address user, uint256 durationMinutes) internal returns (uint256 tokenAmount) {
        require(user != address(0), "BaseModule: user=0");
        require(durationMinutes > 0, "BaseModule: duration=0");
        _moduleSessions[user].push(ModuleSession(durationMinutes, block.timestamp));
        emit SessionRecorded(user, durationMinutes, block.timestamp);
        tokenAmount = durationMinutes.minutesToTokenAmount(18);
        return tokenAmount;
    }
    function sessionCount(address user) external view returns (uint256) {
        return _moduleSessions[user].length;
    }
    function getModuleSessions(address user, uint256 start, uint256 end) external view returns (ModuleSession[] memory) {
        require(end <= _moduleSessions[user].length && start < end, "BaseModule: invalid range");
        uint256 len = end - start;
        ModuleSession[] memory page = new ModuleSession[](len);
        for (uint256 i = 0; i < len; i++) {
            page[i] = _moduleSessions[user][start + i];
        }
        return page;
    }
}

contract SkillForge {
    using SkillLib for uint256;
    address public owner;
    IRewardToken public rewardToken;
    address[] private _modules;
    mapping(address => bool) private _isModule;
    address[] private _users;
    mapping(address => bool) private _isUser;
    mapping(address => uint256) private _totalPoints;
    struct ModuleInfo {
        address moduleAddress;
        string name;
        uint256 totalCompletions;
    }
    mapping(address => ModuleInfo) private _moduleInfo;
    event ModuleRegistered(address indexed module, string name);
    event ModuleUnregistered(address indexed module);
    event PointsRecorded(address indexed module, address indexed user, uint256 points);
    event FundReceived(address indexed sender, uint256 amount);
    event ETHForwarded(address indexed toModule, uint256 amount);
    modifier onlyOwner() {
        require(msg.sender == owner, "SkillForge: owner only");
        _;
    }
    modifier onlyModule() {
        require(_isModule[msg.sender], "SkillForge: module only");
        _;
    }
    constructor(address rewardTokenAddress) {
        require(rewardTokenAddress != address(0), "SkillForge: token=0");
        owner = msg.sender;
        rewardToken = IRewardToken(rewardTokenAddress);
    }
    receive() external payable {
        emit FundReceived(msg.sender, msg.value);
    }
    fallback() external payable {
        emit FundReceived(msg.sender, msg.value);
    }
    function registerModule(address moduleAddr, string calldata name) external onlyOwner {
        require(moduleAddr != address(0), "SkillForge: module=0");
        require(!_isModule[moduleAddr], "SkillForge: already module");
        _isModule[moduleAddr] = true;
        _modules.push(moduleAddr);
        _moduleInfo[moduleAddr] = ModuleInfo({ moduleAddress: moduleAddr, name: name, totalCompletions: 0 });
        emit ModuleRegistered(moduleAddr, name);
    }
    function unregisterModule(address moduleAddr) external onlyOwner {
        require(_isModule[moduleAddr], "SkillForge: not module");
        _isModule[moduleAddr] = false;
        delete _moduleInfo[moduleAddr];
        for (uint256 i = 0; i < _modules.length; i++) {
            if (_modules[i] == moduleAddr) {
                _modules[i] = _modules[_modules.length - 1];
                _modules.pop();
                break;
            }
        }
        emit ModuleUnregistered(moduleAddr);
    }
    function isModule(address moduleAddr) external view returns (bool) {
        return _isModule[moduleAddr];
    }
    function getModules(uint256 start, uint256 end) external view returns (address[] memory, string[] memory) {
        require(end <= _modules.length && start < end, "SkillForge: invalid range");
        uint256 len = end - start;
        address[] memory addrs = new address[](len);
        string[] memory names = new string[](len);
        for (uint256 i = 0; i < len; i++) {
            addrs[i] = _modules[start + i];
            names[i] = _moduleInfo[addrs[i]].name;
        }
        return (addrs, names);
    }
    function fundModule(address moduleAddr) external payable onlyOwner {
        require(_isModule[moduleAddr], "SkillForge: not module");
        require(msg.value > 0, "SkillForge: no value");
        (bool ok, ) = moduleAddr.call{value: msg.value}("");
        require(ok, "SkillForge: forward failed");
        emit ETHForwarded(moduleAddr, msg.value);
    }
    function recordPoints(address user, uint256 points) external {
        require(_isModule[msg.sender], "SkillForge: only modules");
        require(user != address(0), "SkillForge: user=0");
        require(points > 0, "SkillForge: points=0");
        _totalPoints[user] += points;
        if (!_isUser[user]) {
            _isUser[user] = true;
            _users.push(user);
        }
        _moduleInfo[msg.sender].totalCompletions += 1;
        emit PointsRecorded(msg.sender, user, points);
    }
    function totalUsers() external view returns (uint256) {
        return _users.length;
    }
    function userPoints(address user) external view returns (uint256) {
        return _totalPoints[user];
    }
    function getUsers(uint256 start, uint256 end) external view returns (address[] memory) {
        require(end <= _users.length && start < end, "SkillForge: invalid range");
        uint256 len = end - start;
        address[] memory page = new address[](len);
        for (uint256 i = 0; i < len; i++) {
            page[i] = _users[start + i];
        }
        return page;
    }
    function getLeaderboard(uint256 start, uint256 end) external view returns (address[] memory, uint256[] memory) {
        require(end <= _users.length && start < end, "SkillForge: invalid range");
        uint256 len = end - start;
        address[] memory temp = new address[](_users.length);
        for (uint256 i = 0; i < _users.length; i++) {
            temp[i] = _users[i];
        }
        uint256 n = temp.length;
        for (uint256 i = 0; i < n; i++) {
            for (uint256 j = i + 1; j < n; j++) {
                if (_totalPoints[temp[i]] < _totalPoints[temp[j]]) {
                    (temp[i], temp[j]) = (temp[j], temp[i]);
                }
            }
        }
        address[] memory addrs = new address[](len);
        uint256[] memory points = new uint256[](len);
        for (uint256 k = 0; k < len; k++) {
            addrs[k] = temp[start + k];
            points[k] = _totalPoints[addrs[k]];
        }
        return (addrs, points);
    }
}

contract SolidityModule is BaseModule {
    IRewardToken public token;
    SkillForge public managerContract;
    address public moduleAdmin;
    uint256 public constant MAX_MINUTES = 480;
    event TaskCompleted(address indexed user, uint256 duration, uint256 tokenAmount, uint256 ethReward);
    modifier onlyAdmin() {
        require(msg.sender == moduleAdmin || msg.sender == manager, "SolidityModule: admin only");
        _;
    }
    constructor(address manager_, address tokenAddress, string memory name_) BaseModule(manager_, name_) {
        require(tokenAddress != address(0), "SolidityModule: token=0");
        token = IRewardToken(tokenAddress);
        managerContract = SkillForge(manager_);
        moduleAdmin = msg.sender;
    }
    function completeTask(address user, uint256 durationMinutes, bytes calldata /*data*/) external override {
        require(durationMinutes > 0 && durationMinutes <= MAX_MINUTES, "SolidityModule: invalid duration");
        uint256 tokenAmount = _recordSession(user, durationMinutes);
        token.mint(user, tokenAmount);
        managerContract.recordPoints(user, durationMinutes);
        uint256 ethReward = 0;
        uint256 contractBal = address(this).balance;
        if (contractBal > 0) {
            uint256 candidate = (contractBal * durationMinutes) / 10000;
            ethReward = candidate > 0 ? candidate : 0;
            if (ethReward > 0) {
                (bool ok, ) = payable(user).call{value: ethReward}("");
                if (ok) {
                    emit ModuleRewarded(user, tokenAmount, ethReward);
                } else {
                    ethReward = 0;
                }
            }
        }
        emit TaskCompleted(user, durationMinutes, tokenAmount, ethReward);
    }
    function withdrawETH(address payable to, uint256 amount) external onlyAdmin {
        require(address(this).balance >= amount, "SolidityModule: low balance");
        (bool ok, ) = to.call{value: amount}("");
        require(ok, "SolidityModule: withdraw failed");
    }
    function setModuleAdmin(address newAdmin) external onlyAdmin {
        require(newAdmin != address(0), "SolidityModule: admin=0");
        moduleAdmin = newAdmin;
    }
}

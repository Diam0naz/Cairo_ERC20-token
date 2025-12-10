#[cfg(test)]
mod tests {
    // Import your contract's interface
    use erc_20::{ERC20ABIDispatcher, ERC20ABIDispatcherTrait};
    use snforge_std::{
        ContractClassTrait, DeclareResultTrait, declare, start_cheat_caller_address,
        stop_cheat_caller_address,
    };
    use starknet::{ContractAddress, SyscallResultTrait};

    // Helper function to deploy the contract
    fn deploy_contract() -> (ERC20ABIDispatcher, ContractAddress, ContractAddress) {
        let contract = declare("MyToken").unwrap_syscall().contract_class();

        let decimals: u8 = 18;
        let initial_supply: u256 = 1000000_u256;
        let recipient: ContractAddress = 0x123.try_into().unwrap();

        let mut constructor_calldata = array![];
        constructor_calldata.append(decimals.into());
        constructor_calldata.append(initial_supply.low.into());
        constructor_calldata.append(initial_supply.high.into());
        constructor_calldata.append(recipient.into());

        let (contract_address, _) = contract.deploy(@constructor_calldata).unwrap_syscall();
        let dispatcher = ERC20ABIDispatcher { contract_address };

        (dispatcher, contract_address, recipient)
    }

    #[test]
    fn test_constructor() {
        let (token, _contract_addr, recipient) = deploy_contract();

        // Test metadata
        assert(token.name() == "MyToken", 'Wrong name');
        assert(token.symbol() == "MTK", 'Wrong symbol');
        assert(token.decimals() == 18, 'Wrong decimals');

        // Test initial supply
        assert(token.total_supply() == 1000000_u256, 'Wrong total supply');
        assert(token.balance_of(recipient) == 1000000_u256, 'Wrong initial balance');
    }

    #[test]
    fn test_transfer() {
        let (token, contract_addr, sender) = deploy_contract();
        let recipient: ContractAddress = 0x456.try_into().unwrap();

        // Set caller to the initial token holder
        start_cheat_caller_address(contract_addr, sender);

        let amount = 100_u256;
        let success = token.transfer(recipient, amount);

        assert(success, 'Transfer failed');
        assert(token.balance_of(sender) == 999900_u256, 'Wrong sender balance');
        assert(token.balance_of(recipient) == 100_u256, 'Wrong recipient balance');

        stop_cheat_caller_address(contract_addr);
    }

    #[test]
    #[should_panic(expected: ('ERC20: insufficient balance',))]
    fn test_transfer_insufficient_balance() {
        let (token, contract_addr, sender) = deploy_contract();
        let recipient: ContractAddress = 0x789.try_into().unwrap();

        start_cheat_caller_address(contract_addr, sender);

        // Try to transfer more than balance
        token.transfer(recipient, 2000000_u256);
    }

    #[test]
    fn test_approve_and_allowance() {
        let (token, contract_addr, owner) = deploy_contract();
        let spender: ContractAddress = 0xabc.try_into().unwrap();

        start_cheat_caller_address(contract_addr, owner);

        let amount = 500_u256;
        let success = token.approve(spender, amount);

        assert(success, 'Approve failed');
        assert(token.allowance(owner, spender) == amount, 'Wrong allowance');

        stop_cheat_caller_address(contract_addr);
    }

    #[test]
    fn test_transfer_from() {
        let (token, contract_addr, owner) = deploy_contract();
        let spender: ContractAddress = 0xdef.try_into().unwrap();
        let recipient: ContractAddress = 0x111.try_into().unwrap();

        // Check initial balance
        let initial_balance = token.balance_of(owner);
        assert(initial_balance == 1000000_u256, 'Wrong initial balance');

        // Owner approves spender
        start_cheat_caller_address(contract_addr, owner);
        token.approve(spender, 500_u256);
        stop_cheat_caller_address(contract_addr);

        // Spender transfers from owner to recipient
        start_cheat_caller_address(contract_addr, spender);
        let success = token.transfer_from(owner, recipient, 300_u256);
        stop_cheat_caller_address(contract_addr);

        assert(success, 'TransferFrom failed');

        let owner_balance = token.balance_of(owner);
        let recipient_balance = token.balance_of(recipient);
        let remaining_allowance = token.allowance(owner, spender);

        assert(owner_balance == 999700_u256, 'Wrong owner balance');
        assert(recipient_balance == 300_u256, 'Wrong recipient balance');
        assert(remaining_allowance == 200_u256, 'Wrong remaining allowance');
    }

    #[test]
    #[should_panic(expected: ('ERC20: insufficient allowance',))]
    fn test_transfer_from_insufficient_allowance() {
        let (token, contract_addr, owner) = deploy_contract();
        let spender: ContractAddress = 0x222.try_into().unwrap();
        let recipient: ContractAddress = 0x333.try_into().unwrap();

        // Owner approves spender
        start_cheat_caller_address(contract_addr, owner);
        token.approve(spender, 100_u256);
        stop_cheat_caller_address(contract_addr);

        // Spender tries to transfer more than allowance
        start_cheat_caller_address(contract_addr, spender);
        token.transfer_from(owner, recipient, 200_u256);
    }

    #[test]
    fn test_camel_case_functions() {
        let (token, _contract_addr, recipient) = deploy_contract();

        // Test camelCase variants
        assert(token.totalSupply() == 1000000_u256, 'Wrong totalSupply');
        assert(token.balanceOf(recipient) == 1000000_u256, 'Wrong balanceOf');
    }

    #[test]
    fn test_custom_decimals() {
        // Deploy with custom decimals
        let contract = declare("MyToken").unwrap_syscall().contract_class();

        let decimals: u8 = 6; // Custom decimals like USDC
        let initial_supply: u256 = 1000000_u256;
        let recipient: ContractAddress = 0x444.try_into().unwrap();

        let mut constructor_calldata = array![];
        constructor_calldata.append(decimals.into());
        constructor_calldata.append(initial_supply.low.into());
        constructor_calldata.append(initial_supply.high.into());
        constructor_calldata.append(recipient.into());

        let (contract_address, _) = contract.deploy(@constructor_calldata).unwrap_syscall();
        let token = ERC20ABIDispatcher { contract_address };

        assert(token.decimals() == 6, 'Custom decimals failed');
    }

    #[test]
    fn test_zero_transfer() {
        let (token, contract_addr, sender) = deploy_contract();
        let recipient: ContractAddress = 0x555.try_into().unwrap();

        start_cheat_caller_address(contract_addr, sender);

        let success = token.transfer(recipient, 0_u256);

        assert(success, 'Zero transfer failed');
        assert(token.balance_of(sender) == 1000000_u256, 'Balance changed');

        stop_cheat_caller_address(contract_addr);
    }

    #[test]
    fn test_approve_overwrite() {
        let (token, contract_addr, owner) = deploy_contract();
        let spender: ContractAddress = 0x666.try_into().unwrap();

        start_cheat_caller_address(contract_addr, owner);

        // First approval
        token.approve(spender, 100_u256);
        assert(token.allowance(owner, spender) == 100_u256, 'First approval failed');

        // Overwrite approval
        token.approve(spender, 500_u256);
        assert(token.allowance(owner, spender) == 500_u256, 'Overwrite failed');

        stop_cheat_caller_address(contract_addr);
    }
}

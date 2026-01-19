/*
/// Module: uniswapv1_move
*/

// For Move coding conventions, see
// https://docs.sui.io/concepts/sui-move-concepts/conventions


/*
Global storage.
    Reserve A
    Reserve B
    LP Token Total supply

    Mapping for LP -> LP token shares

    K:

    Token A: SUI
    Token B: USD


*/

// Create Pool
/*
    Token A: SUI
    Token B: Any Token.uniswapv1_move

    Fees: 0.3%, will be using 1000 -> 100% to keep 

    tokenA initial amount: 
    tokenB initial amount: 

*/

// Add liquidity
/*
    Token A: amount
    Token B will be calculated accordingly
*/

// Remove Liquidity
/*
    Amount to remove,
    Calculate the LPs% stake in the entire pool
    Transfer the funds
    Update the Reserve, Mapping
*/

// Swap
/*
    Input of Token A
    Deduct the fee, 
    Calculate the return of TokenB
    Update the Reserves
    Send back the funds to user.
*/


// Getter function
/*
    Get current price wrt. token A
    Get current price wrt. token B
*/
/*
Fees: 
    100% = 10_000 bps
    10% =  1_000 bps
    1% = 100 bps
    0.1% = 10 bps
    0.01 = 1 bps

    0.3% = 30 bps
*/

module uniswapv1_move::uniswapv1_move;

use std::string::String;
use sui::table;
use std::unit_test::assert_eq;


const E_NO_LP_FOUND:u64 = 601;
const E_NOT_ENOUGH_LP_TOKENS:u64 = 602;

public struct POOL has key{
    id: UID,
    
    tokenB: String, // TokenA: SUI
    fees:u16, // 100% = 10_000
    
    reserveToken0: u256,
    reserveToken1: u256,
    
    lpSupply:u256,
    
    lpShare: table::Table<address, u256>// Mapping of user address to % share hold
}

/*
    Add sui funds to the contract pool
    Add new token funds to contract as well
*/
public fun create_pool(tokenB: String, fees: u16, token0Amount:u256, token1Amount:u256 ,ctx:&mut TxContext ) {

    let k = (token0Amount * token1Amount) as u128;
    let initial_supply = std::u128::sqrt(k ) as u256;

    let mut lp_share_table = table::new<address, u256>(ctx);
    table::add(&mut lp_share_table, tx_context::sender(ctx), initial_supply);

    let pool = POOL {
        id:object::new(ctx),
        tokenB:tokenB,
        fees:fees,
        reserveToken0: token0Amount as u256,
        reserveToken1:token1Amount as u256,
        lpSupply:initial_supply,
        lpShare:lp_share_table,
    };
    transfer::share_object(pool);

}
/*
1. Check if the address with liquidity already exists,
2. ✅ Calculate the tokenB with current reserve price
3. take the token0 and token1 input and add into the pool
4. ✅ Update the reserve
5. ✅ Update the lpShare mapping
6. ✅ Update the lpSupply
*/

public fun add_liquidity(token0Amount: u256, pool: &mut POOL, ctx:&mut TxContext) {
    let token1Required = (token0Amount * pool.reserveToken1) / pool.reserveToken0; // Amount of token1 to deposite
    // TODO, Take input from user token0 & token1

    // Calculate new LP minted for user
    let newLPMinted = (token0Amount * pool.lpSupply)/ pool.reserveToken0;
    
    // Update the pool reserves
    pool.reserveToken0 = pool.reserveToken0 + token0Amount;
    pool.reserveToken1 = pool.reserveToken1 + token1Required;
    // Update the lpSupply
    pool.lpSupply = pool.lpSupply + newLPMinted;

    // Update the user shares into the table.
    if(pool.lpShare.contains(ctx.sender())){
        let currentLP = pool.lpShare.borrow_mut(ctx.sender());
        *currentLP = *currentLP + newLPMinted;
    }
    else{
        pool.lpShare.add(ctx.sender(), newLPMinted);
    }
    
}

/*
1. Take the token0 from user
2. ✅ Calculate output token1 to the user
3. ✅ Update the reserves 
4. Send token1 back to user
*/
public fun swap_token0_token1(token0Amount: u256, pool: &mut POOL, _ctx:&mut TxContext):u256{
    //TODO, take token input 

    let fees = (token0Amount * (pool.fees as u256))/10_000;
    // let amountToken0AfterFee = token0Amount * (pool.fees as u256); // Deduct the fee from user.
    let amountToken0AfterFee = token0Amount - fees;

    // Calculate amount of token1 user will receive after deducting the fees.
    let amountToken1Out =  (pool.reserveToken0 * pool.reserveToken1) /(pool.reserveToken0 + amountToken0AfterFee);

    let transferToken1ToUser = pool.reserveToken1 - amountToken1Out;
    pool.reserveToken0 = pool.reserveToken0 + token0Amount;
    
    pool.reserveToken1 = amountToken1Out;

    transferToken1ToUser

    // TODO, send token1 to the user

}

/*
0. ✅ Check if user contains any share or not
1. ✅ Calculate the LP ownership, 
2. ✅ Check the requested amount should be less than ownership
2.1 ✅ Calculate user % share
3. ✅ Calculate returns of Token0 & token1
4. ✅ Update the reservers
5. ✅ Update the lpSupply
6. ✅ Update the lpShare
7. Send both token back to user
*/
public fun remove_liquidity(lpTokenAmount: u256, pool: &mut POOL, ctx: &mut TxContext){
    assert!(pool.lpShare.contains(ctx.sender()), E_NO_LP_FOUND);

    let userLPShare = pool.lpShare.borrow_mut(ctx.sender());
    assert!(lpTokenAmount <= *userLPShare, E_NOT_ENOUGH_LP_TOKENS);
    let currentToken_A_Reserve = pool.reserveToken0;
    let currentToken_B_Reserve = pool.reserveToken1;

    // let userLPSharePercentage = lpTokenAmount / pool.lpSupply; // Calculate user percentage share in the pool
    
    let token0AssetWithdrawal = (pool.reserveToken0 * lpTokenAmount) / pool.lpSupply;
    let token1AssetWithdrawal = (pool.reserveToken1 * lpTokenAmount )/ pool.lpSupply;
    
    pool.reserveToken0 = currentToken_A_Reserve - token0AssetWithdrawal;
    pool.reserveToken1 = currentToken_B_Reserve - token1AssetWithdrawal;
    pool.lpSupply = pool.lpSupply - lpTokenAmount;
    *userLPShare = *userLPShare - lpTokenAmount;

    // TODO, send both token back to user.

}


// Getter functions
public fun get_price_0(){}
public fun get_price_1(){}
public fun get_reserves(){}


#[test_only]
use sui::test_scenario;


#[test]
fun test_create_pool(){
    let adr1 = @0xA1;
    let adr2 = @0xA2;

    let initialTokenA = 10_000_000_000; // 10 Token
    let initialTokenB = 20_000_000_000_000; // 20,000 Token

    // Creat a pool with tokenA: 10, tokenB: 20,000
    let mut scenario = test_scenario::begin(adr1);{
        create_pool(
        b"USDT".to_string(), 
        30, // 0.3% = 30
        initialTokenA, // 10 token with 9 decimal
        initialTokenB, // 20_000 tokens with 9 decimals
        scenario.ctx());
    };

    // Check the LPs. reserveToken0, reserveToken1
    scenario.next_tx(adr1);{
        let pool = scenario.take_shared<POOL>();
        
        assert_eq!(pool.reserveToken0, initialTokenA); // Reserve of token0
        assert_eq!(pool.reserveToken1, initialTokenB); // Reserve of token1

        // Check lpSupply
        let k = (initialTokenA * initialTokenB) as u128;
        assert_eq!(pool.lpSupply, std::u128::sqrt(k) as u256);

        // Check the LPs balance
        let lpShare = pool.lpShare.borrow(adr1);
        assert_eq!(*lpShare, std::u128::sqrt(k) as u256);
        
        test_scenario::return_shared(pool);
    };
    // 19_354_838_709_678
    // 1813_221_787_761

    // Swap token A with token B
    scenario.next_tx(adr1);{
        let mut pool = scenario.take_shared<POOL>();
        let token_1_ToUser = swap_token0_token1(1_000_000_000, &mut pool, scenario.ctx());
        
        // Amount of token1 received by user
        assert_eq!(token_1_ToUser, 1_813_221_787_761);
        test_scenario::return_shared(pool);

    };

    // Check the LPs. reserveToken0, reserveToken1 After SWAP
    scenario.next_tx(adr1);{
        let pool = scenario.take_shared<POOL>();

        /*
            TokenA_ReserveOld: 10 SUI 
            TokenB_ReserveOld: USDT/ 20_000 Token B

            InputTokenA: 1 SUI

            TokenA_ReserveNew: 10+1 = 11 SUI, 11 with 9 decimal
            TokenB_ReserveNew: 
                first deduct the fee: (1 * 30)/10_000 = 3_000_000 (With decimal)
                Amount after fees: 1_000_000_000 - 3_000_000 = 997_000_000
                AmountBOut = k/ oldReserveA + Amount_after_fees 
                           = ( 10 * 20_000 )/  10 * 10^9 + 997_000_000 (add, 9 decimal to each)
                           = 18,18,67,78,212

        */
        assert_eq!(pool.reserveToken0, initialTokenA + 1_000_000_000); // Reserve of token0
        assert_eq!(pool.reserveToken1, 18_186_778_212_239); // Reserve of token1

        // // Check lpSupply
        // let k = (initialTokenA * initialTokenB) as u128;
        // assert_eq!(pool.lpSupply, std::u128::sqrt(k) as u256);

        // // Check the LPs balance
        // let lpShare = pool.lpShare.borrow(adr1);
        // assert_eq!(*lpShare, std::u128::sqrt(k) as u256);
        
        test_scenario::return_shared(pool);
    };

    // Add new Liquidity
    /*  1. ✅ Add new liquidity to the pool
        2. ✅ Check the reserve0 & reserve1
        3. ✅ check lpSupply
        4. ✅ check lpshare
        5. ✅ Add the liquidity from same address to check the same
    */
    scenario.next_tx(adr2);{

        let newAddLiquidityToken0:u256 = 5_000_000_000; // 5 SUI
        let mut pool = scenario.take_shared<POOL>();
        let reserveABeforeLiq = pool.reserveToken0;
        let reserveBBeforeLiq = pool.reserveToken1;
        let oldLpSupply = pool.lpSupply;
        
        add_liquidity( newAddLiquidityToken0, &mut pool, scenario.ctx());

        assert_eq!(pool.reserveToken0, reserveABeforeLiq + newAddLiquidityToken0); // Verifying token0 Reserves

        let token1Reserves = (newAddLiquidityToken0 * reserveBBeforeLiq)/reserveABeforeLiq;
        assert_eq!(pool.reserveToken1, reserveBBeforeLiq + token1Reserves);

        // Check the Lp supply after adding
        let lpMinted = (newAddLiquidityToken0 * pool.lpSupply) / pool.reserveToken0;

        let mintedLp = pool.lpShare.borrow_mut(adr2);
        assert_eq!(*mintedLp, lpMinted);

        // Check Total LP supply shold be updated. 
        assert_eq!(pool.lpSupply, lpMinted + oldLpSupply);

        test_scenario::return_shared(pool);
    };

    // Adding the Liquidity from add1 just to make sure that the same address should able to add liquidity again and everything must be same
    scenario.next_tx(adr1);{

        let newAddLiquidityToken0:u256 = 5_000_000_000; // 5 SUI
        let mut pool = scenario.take_shared<POOL>();
        let reserveABeforeLiq = pool.reserveToken0;
        let reserveBBeforeLiq = pool.reserveToken1;
        let oldLpSupply = pool.lpSupply;
        
        add_liquidity( newAddLiquidityToken0, &mut pool, scenario.ctx());

        assert_eq!(pool.reserveToken0, reserveABeforeLiq + newAddLiquidityToken0); // Verifying token0 Reserves

        let token1Reserves = (newAddLiquidityToken0 * reserveBBeforeLiq)/reserveABeforeLiq;
        assert_eq!(pool.reserveToken1, reserveBBeforeLiq + token1Reserves);

        // // Check the Lp supply after adding
        let lpMinted = (newAddLiquidityToken0 * pool.lpSupply) / pool.reserveToken0;

        let mintedLp = pool.lpShare.borrow_mut(adr1);
        assert_eq!(*mintedLp, lpMinted + 447213595499); //447213595499 it a share of add1 received at the time of pool creation

        // // Check Total LP supply shold be updated. 
        assert_eq!(pool.lpSupply, lpMinted + oldLpSupply);

        test_scenario::return_shared(pool);
    };

    // Remove liquidity
    /*
        1. ✅ Get the users current pool share
        2. ✅ Remove all the share
        3. ✅ Check the Reserve0 & Reserve1 after withdrawal
        4. ✅ The mapping for lpshare for addr2 must be 0
        5. ✅  lpsupply must be reduceed
    */
    scenario.next_tx(adr2); {
        let mut pool = scenario.take_shared<POOL>();

        let reserved_A_Old = pool.reserveToken0;
        let reserved_B_Old = pool.reserveToken1;
        
        // @note DO NOT DELETE
        // Always, Always, Multiply firsts, then only divide
        // let userLPSharePercentage = *pool.lpShare.borrow(adr2) / pool.lpSupply;

        let user_token_A_Output = (reserved_A_Old * *pool.lpShare.borrow(adr2) )/ pool.lpSupply;
        let user_token_B_Output = (reserved_B_Old * *pool.lpShare.borrow(adr2)) / pool.lpSupply;

        let mintedLp = pool.lpShare.borrow_mut(adr2);
        remove_liquidity(*mintedLp , &mut pool, scenario.ctx());

        // We are withdrawing 100% of liquidity so is must be 0
        assert_eq!(*pool.lpShare.borrow(adr2),0);

        //total lpSupply must be reduced
        assert_eq!(pool.lpSupply, 650492502544); // 650492502544 Manually Calculated with the 

        // Checking the Reserved are deducted correctly or not.
        assert_eq!(pool.reserveToken0, reserved_A_Old - user_token_A_Output );
        assert_eq!(pool.reserveToken1, reserved_B_Old - user_token_B_Output );

        test_scenario::return_shared(pool);

    };



    scenario.end();
}
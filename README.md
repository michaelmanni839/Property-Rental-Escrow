# 🏠 Property Rental Escrow Smart Contract

A comprehensive Clarity smart contract for managing property rentals with secure escrow functionality on the Stacks blockchain.

## 🚀 Features

- **🏘️ Property Management**: Create and list rental properties
- **📝 Rental Agreements**: Automated lease creation and management  
- **💰 Escrow Services**: Secure handling of security deposits and rent payments
- **⚖️ Dispute Resolution**: Built-in dispute handling system
- **🔒 Secure Payments**: Automated rent collection and distribution

## 🛠️ Contract Functions

### Property Management
- `create-property` - List a new rental property
- `get-property` - Retrieve property details
- `get-property-count` - Get total number of properties

### Rental Agreements
- `create-rental-agreement` - Start a new lease with escrow deposit
- `get-rental-agreement` - View rental agreement details
- `terminate-lease` - End a rental agreement
- `get-rental-count` - Get total number of rentals

### Payment Management
- `pay-rent` - Submit monthly rent payment to escrow
- `release-rent` - Landlord releases rent from escrow (with fees)
- `get-rent-payment` - Check payment status for specific month
- `get-escrow-balance` - View current escrow balances

### Security Deposits
- `release-security-deposit` - Return deposit to tenant after lease ends

### Dispute Resolution
- `initiate-dispute` - File a dispute between tenant/landlord
- `resolve-dispute` - Contract owner resolves disputes and distributes funds
- `get-dispute` - View dispute details

### Admin Functions
- `update-contract-fee` - Modify platform fee (contract owner only)
- `get-contract-fee` - View current fee percentage

## 📋 Usage Instructions

### For Property Owners:
1. **List Property**: Call `create-property` with rent amount, security deposit, and address
2. **Accept Tenant**: Tenant calls `create-rental-agreement` and deposits funds automatically
3. **Collect Rent**: Call `release-rent` monthly after tenant pays (small fee deducted)
4. **Return Deposit**: Use `release-security-deposit` when lease ends

### For Tenants:
1. **Rent Property**: Call `create-rental-agreement` with desired property ID and lease duration
2. **Pay Monthly Rent**: Use `pay-rent` function each month
3. **File Disputes**: Call `initiate-dispute` if issues arise

### Fee Structure:
- Platform fee: 0.5% of rent payments (configurable by contract owner)
- Fees are automatically deducted when landlords release rent payments

## 🔧 Development Setup

```bash
# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test

# Deploy to devnet
clarinet deploy --devnet
```

## 📖 Contract Details

- **Language**: Clarity
- **Network**: Stacks Blockchain
- **Contract Size**: ~200 lines
- **Error Handling**: Comprehensive error codes for all edge cases

## 🔐 Security Features

- ✅ Owner authorization checks
- ✅ Escrow balance validation  
- ✅ Dispute protection during fund releases
- ✅ Input validation and sanitization
- ✅ Secure fund transfers with proper error handling

## ⚠️ Error Codes

- `100`: Unauthorized access
- `101`: Invalid property data
- `102`: Property not available
- `103`: Insufficient funds
- `104`: Resource already exists
- `105`: Resource not found
- `106`: Invalid state transition
- `107`: Expired lease/deadline
- `108`: Active dispute blocks action

## 📄 License

This project is open source and available under the MIT License.

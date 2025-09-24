# Sign Vault 🔐

**A Decentralized Digital Signature & Document Verification Platform on Stacks**

Sign Vault is an innovative Clarity smart contract that enables secure, multi-party document signing with built-in verification, reputation tracking, and economic incentives. Perfect for legal agreements, business contracts, and any scenario requiring tamper-proof digital signatures.

## ✨ Features

### Core Functionality
- **Multi-Party Signing**: Support for up to 20 signers per document
- **Cryptographic Verification**: SHA-256 document hashes ensure integrity
- **Time-Locked Contracts**: Automatic expiry for time-sensitive agreements
- **Immutable Records**: Blockchain-based proof of signing events

### Advanced Features
- **Reputation System**: Track signer reliability and completion rates
- **Reward Distribution**: Economic incentives for document completion
- **Template Marketplace**: Reusable document templates with creator fees
- **Emergency Controls**: Admin pause functionality for security

### Security & Compliance
- **Access Control**: Role-based permissions and authorization checks
- **Input Validation**: Comprehensive parameter validation
- **Anti-Replay**: Prevention of duplicate signatures
- **Audit Trail**: Complete transaction history with timestamps

## 🚀 Getting Started

### Prerequisites
- Stacks wallet (Hiro Wallet, Xverse, etc.)
- STX tokens for transaction fees
- Clarity CLI for local development

### Deployment
1. Deploy the contract to Stacks testnet or mainnet
2. Set initial platform fee (default: 1 STX)
3. Contract is immediately ready for use

### Basic Usage

#### Creating a Document
```clarity
(contract-call? .sign-vault create-document
  document-hash       ;; (buff 32) - SHA-256 hash of document
  "Contract Title"    ;; (string-ascii 100) - Document title
  u"Description"      ;; (string-utf8 500) - Document description  
  (list signer1 signer2) ;; Required signers
  u144               ;; Expiry in blocks (~24 hours)
  u2000000           ;; Reward pool (2 STX in microSTX)
)
```

#### Signing a Document
```clarity
(contract-call? .sign-vault sign-document
  u1                 ;; Document ID
  signature-hash     ;; (buff 32) - Your signature hash
)
```

#### Finalizing a Document
```clarity
(contract-call? .sign-vault finalize-document u1)
```

## 📊 Data Structures

### Document Structure
```clarity
{
  creator: principal,
  document-hash: (buff 32),
  title: (string-ascii 100),
  description: (string-utf8 500),
  required-signers: (list 20 principal),
  signatures: (list 20 {signer, timestamp, signature-hash}),
  expiry-block: uint,
  is-finalized: bool,
  creation-time: uint,
  reward-pool: uint
}
```

### Reputation System
```clarity
{
  total-signed: uint,
  successful-completions: uint,
  reliability-score: uint  ;; 0-100 percentage
}
```

## 🔍 Read-Only Functions

### Document Information
- `get-document(document-id)` - Get complete document details
- `get-document-status(document-id)` - Get signing progress
- `has-user-signed(document-id, user)` - Check if user signed

### User & Platform Data  
- `get-signer-reputation(signer)` - Get user's reputation score
- `verify-signature(document-id, signer)` - Verify a specific signature
- `get-platform-info()` - Get contract configuration

### Templates
- `get-template(template-id)` - Get template details

## 💰 Economics

### Fee Structure
- **Platform Fee**: 1 STX per document creation (configurable)
- **Template Fees**: Set by template creators
- **Reward Distribution**: Automatic upon document completion

### Reward Mechanism
- Creators fund reward pools when creating documents
- Rewards automatically distributed to all signers upon completion
- Failed/expired documents return rewards to creator

## 🛡️ Security Features

### Access Control
- **Creator Rights**: Can create documents and templates
- **Signer Rights**: Can only sign authorized documents
- **Admin Rights**: Platform fee updates and emergency controls

### Validation & Protection
- Document hash validation
- Signature uniqueness enforcement
- Expiry time checks
- Authorized signer verification
- Contract pause mechanism

### Error Handling
- Comprehensive error codes (100-108)
- Graceful failure modes
- Input sanitization
- State consistency checks

## 🏗️ Architecture

### Storage Optimization
- Efficient map structures for O(1) lookups
- Minimal on-chain data storage
- Gas-optimized operations

### Event System
- Document lifecycle events
- Signing notifications  
- Template creation events
- Administrative actions

## 🧪 Testing

### Test Scenarios
1. **Happy Path**: Complete document signing workflow
2. **Edge Cases**: Expired documents, unauthorized signers
3. **Security**: Replay attacks, invalid signatures
4. **Economics**: Fee collection, reward distribution

### Integration Testing
- Multi-signer coordination
- Template marketplace functionality
- Reputation system accuracy

## 📈 Use Cases

### Business Applications
- **Legal Contracts**: Multi-party legal agreements
- **Corporate Governance**: Board resolutions and voting
- **Supply Chain**: Vendor agreements and certifications
- **Real Estate**: Property transfers and lease agreements

### Technical Applications  
- **Multi-Signature Wallets**: Enhanced with reputation
- **DAO Proposals**: Governance with accountability
- **Academic Credentials**: Verified certificate issuance
- **Insurance Claims**: Multi-party claim processing

## 🔧 Administration

### Owner Functions
- `set-platform-fee(new-fee)` - Update platform fees
- `toggle-contract-pause()` - Emergency pause/unpause

### Monitoring
- Track document creation rates
- Monitor completion percentages
- Analyze signer reputation trends
- Fee collection analytics

## 🤝 Contributing

Sign Vault is designed for production use with room for extensions:
- Additional signature algorithms
- Integration with external identity providers
- Mobile SDK development
- Advanced analytics dashboard

## 📄 License

This smart contract is provided as-is for educational and commercial use. Ensure proper testing before mainnet deployment.

---

**Sign Vault** - Securing digital agreements on the Stacks blockchain ⚡

For support and updates, monitor the contract events and maintain proper backup procedures for critical documents.

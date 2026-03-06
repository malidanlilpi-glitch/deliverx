
DeliverX is a decentralized courier tracking system built on the Stacks blockchain using Clarity smart contracts. It provides transparent, immutable proof-of-delivery through NFT-based delivery receipts, ensuring accountability and trust in the shipping process.

## Features

- **Package Registration**: Senders can register packages with destination details and metadata
- **Courier Assignment**: Package owners can assign verified couriers to deliveries
- **Real-time Status Updates**: Track packages through multiple stages (registered, in-transit, delivered, cancelled)
- **Proof-of-Delivery NFTs**: Automatic minting of unique NFT receipts upon successful delivery
- **Courier Management**: Register and manage courier profiles with reputation tracking
- **Dispute Resolution**: Built-in mechanisms for handling delivery disputes
- **Delivery History**: Complete immutable audit trail of all package movements
- **Multi-signature Confirmation**: Optional signature requirements for high-value deliveries

## Contract Architecture

### Main Contract: `deliverx-core`

The core contract handles:
- Package lifecycle management
- Courier registration and verification
- Status transitions and validations
- NFT minting for proof-of-delivery
- Event logging and tracking
- Fee management and distribution

## Package Status Flow

```
REGISTERED → ASSIGNED → IN_TRANSIT → DELIVERED
     ↓           ↓            ↓
  CANCELLED  CANCELLED  CANCELLED/DISPUTED
```

## Data Structures

### Package
- Package ID (unique identifier)
- Sender address
- Recipient details
- Courier assignment
- Current status
- Delivery metadata
- Timestamp information
- Delivery fee

### Courier
- Principal address
- Registration status
- Completed deliveries
- Reputation score
- Active delivery count

### Delivery NFT
- Unique token ID
- Package reference
- Delivery timestamp
- Courier principal
- Recipient confirmation

## Usage

### For Senders

1. Register a new package with destination details
2. Assign a verified courier
3. Track package status in real-time
4. Receive delivery confirmation NFT

### For Couriers

1. Register as a courier
2. Get assigned to packages
3. Update package status during transit
4. Complete delivery and trigger NFT minting
5. Build reputation through successful deliveries

### For Recipients

1. Receive notification of incoming package
2. Confirm delivery upon receipt
3. Receive proof-of-delivery NFT
4. Raise disputes if necessary

## Security Features

- Only authorized couriers can update package status
- Package owners control courier assignments
- Immutable delivery records
- Multi-level validation checks
- Prevention of double-spending and status manipulation

## Getting Started

### Prerequisites
- Clarinet installed
- Node.js (for testing)
- Stacks wallet

### Installation

```bash
clarinet check
clarinet test
```

### Deployment

```bash
clarinet integrate
```

## Testing

Run the full test suite:
```bash
npm test
```

## Smart Contract Functions

### Public Functions

- `register-package`: Create a new package entry
- `assign-courier`: Assign courier to package
- `update-status`: Update package delivery status
- `complete-delivery`: Mark package as delivered and mint NFT
- `register-courier`: Register as a delivery courier
- `cancel-package`: Cancel an active package
- `dispute-delivery`: Raise a delivery dispute

### Read-Only Functions

- `get-package-info`: Retrieve package details
- `get-courier-info`: Get courier profile
- `get-delivery-nft`: Fetch NFT details
- `get-package-status`: Check current package status
- `get-courier-stats`: View courier performance metrics

## Future Enhancements

- Multi-package batch operations
- Insurance integration
- Dynamic pricing based on distance/weight
- Rating system for couriers and senders
- Integration with physical IoT tracking devices
- Cross-chain delivery tracking

## License

MIT License

## Contributing

Contributions are welcome! Please submit issues and pull requests.

## Support

For questions and support, please open an issue in the repository.

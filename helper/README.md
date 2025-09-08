# B.UPI Helper Servers

This directory contains helper servers for the B.UPI demo application.

## Servers

### 1. Bitcoin Server (`server.js`)
- **Port**: 3000
- **Purpose**: Bitcoin testnet transactions
- **Features**:
  - Sign and broadcast Bitcoin testnet transactions
  - Uses WIF (Wallet Import Format) private keys
  - Integrates with Blockstream testnet API
  - Supports P2WPKH (native segwit) addresses

### 2. Razorpay Server (`razorpay-server.js`)
- **Port**: 3001
- **Purpose**: INR payouts via Razorpay
- **Features**:
  - Fixed sender account (B.UPI demo account)
  - UPI ID payouts to vendors
  - Webhook simulation for demo mode
  - Admin panel for configuration
  - Support for both demo and production modes

## Quick Start

### Install Dependencies
```bash
cd helper
npm install
```

### Run Both Servers
```bash
npm start
```

### Run Individual Servers
```bash
npm run bitcoin    # Bitcoin server on port 3000
npm run razorpay   # Razorpay server on port 3001
```

### Development Mode
```bash
npm run dev        # Both servers with auto-reload
```

## Environment Variables

Create a `.env` file in the `helper/` directory:

```env
# Bitcoin Server
PORT=3000
FEE_RATE=10

# Razorpay Server
RAZORPAY_KEY_ID=rzp_test_your_key_id
RAZORPAY_KEY_SECRET=your_secret_key
SENDER_ACCOUNT=1234567890
SENDER_IFSC=HDFC0001234
SENDER_NAME=B.UPI Demo Account
SENDER_CONTACT=+919876543210
SENDER_EMAIL=demo@bupi.com
WEBHOOK_URL=http://localhost:3001/webhook
WEBHOOK_SECRET=bupi_demo_secret_123
```

## API Endpoints

### Bitcoin Server (Port 3000)

#### POST /send
Create and broadcast a Bitcoin transaction.

**Request:**
```json
{
  "wif": "cVwfreZB3i8iv9JpdSf9J88Xarkp5wCUzFJzYbtYtU8fR2KMgf7N",
  "toAddress": "tb1qexample...",
  "amountSats": 10000,
  "feeRate": 10
}
```

**Response:**
```json
{
  "txid": "abc123...",
  "rawHex": "01000000...",
  "feeSats": 150,
  "usedUtxos": [...],
  "changeSats": 5000
}
```

### Razorpay Server (Port 3001)

#### POST /payout
Create a UPI payout to vendor.

**Request:**
```json
{
  "upiId": "vendor@paytm",
  "amount": 100,
  "purpose": "B.UPI Vendor Payment",
  "notes": "Payment for services"
}
```

**Response:**
```json
{
  "payoutId": "pout_abc123...",
  "status": "queued",
  "amount": 100,
  "upiId": "vendor@paytm",
  "createdAt": "2024-01-01T12:00:00.000Z",
  "referenceId": "bupi_1234567890_abc12345"
}
```

#### GET /payout/:id
Get payout status.

#### POST /webhook
Razorpay webhook endpoint for payout status updates.

#### GET /admin
Admin panel for webhook configuration and testing.

## Admin Panel

Access the Razorpay admin panel at `http://localhost:3001/admin`

Features:
- Toggle webhook enabled/disabled
- Configure webhook URL and secret
- View sender account details
- Test payouts
- Monitor recent activity

## Integration with B.UPI App

The Flutter app can call these servers:

```dart
// Bitcoin payout
final response = await http.post(
  Uri.parse('http://localhost:3000/send'),
  headers: {'Content-Type': 'application/json'},
  body: jsonEncode({
    'wif': userWif,
    'toAddress': btcAddress,
    'amountSats': sats,
  }),
);

// Razorpay payout
final response = await http.post(
  Uri.parse('http://localhost:3001/payout'),
  headers: {'Content-Type': 'application/json'},
  body: jsonEncode({
    'upiId': vendorUpiId,
    'amount': amountInr,
    'purpose': 'B.UPI Vendor Payment',
  }),
);
```

## Directory Structure

```
helper/
├── package.json           # Node.js dependencies and scripts
├── server.js             # Bitcoin testnet server
├── razorpay-server.js    # Razorpay payout server
├── README.md             # This file
└── .env                  # Environment variables (create this)
```

## Demo Mode

Both servers support demo mode:

- **Bitcoin**: Uses testnet, no real funds required
- **Razorpay**: Uses demo keys, simulates payouts and webhooks

## Security Notes

- Never use mainnet private keys in development
- Keep Razorpay keys secure
- Use environment variables for sensitive data
- Webhook signatures should be verified
- Demo mode is for testing only

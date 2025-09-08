# B.UPI Setup Guide

## Quick Start

### 1. Start Helper Servers

```bash
# Navigate to helper directory
cd helper

# Install dependencies
npm install

# Start both servers
npm start
```

This will start:
- **Bitcoin Server** on port 3000
- **Razorpay Server** on port 3001

### 2. Run Flutter App

```bash
# In the main project directory
flutter run -d chrome
```

## Features Now Available

### ✅ Integrated Services

1. **Bitcoin Cash-Out**
   - Uses Bitcoin helper server
   - Requires WIF (Wallet Import Format) private key
   - Sends real Bitcoin testnet transactions
   - Records transaction details in app

2. **Razorpay Payouts**
   - Uses Razorpay helper server
   - Creates UPI payouts to vendors
   - Works in demo mode (no real money)
   - Records payout details in app

3. **Server Status**
   - Real-time status indicators
   - Shows if helper servers are running
   - Prevents actions when servers are down

### 🔧 Helper Server Features

#### Bitcoin Server (Port 3000)
- Sign and broadcast Bitcoin testnet transactions
- Uses Blockstream testnet API
- Supports P2WPKH (native segwit) addresses
- Returns transaction ID and details

#### Razorpay Server (Port 3001)
- Create UPI payouts to vendors
- Fixed sender account (B.UPI demo)
- Admin panel at `http://localhost:3001/admin`
- Webhook simulation for demo mode

## Testing the Integration

### 1. Test Bitcoin Cash-Out
1. Click "Cash Out (BTC)" button
2. Enter a Bitcoin testnet address
3. Enter amount in BTC
4. Enter a WIF private key (testnet only!)
5. Confirm transaction
6. Check transaction in Blockstream testnet explorer

### 2. Test Razorpay Payout
1. Click "Razorpay Payout" button
2. Enter vendor UPI ID (e.g., `vendor@paytm`)
3. Enter amount in INR
4. Enter payment purpose
5. Confirm payout
6. Check admin panel at `http://localhost:3001/admin`

### 3. Check Server Status
- The app shows real-time status of both servers
- Green checkmark = server running
- Red X = server not running

## Environment Configuration

### For Production (Optional)
Create `helper/.env` file:

```env
# Bitcoin Server
PORT=3000
FEE_RATE=10

# Razorpay Server
RAZORPAY_KEY_ID=rzp_live_your_key_id
RAZORPAY_KEY_SECRET=your_live_secret
SENDER_ACCOUNT=your_account_number
SENDER_IFSC=your_ifsc_code
SENDER_NAME=Your Business Name
SENDER_CONTACT=+919876543210
SENDER_EMAIL=business@example.com
WEBHOOK_URL=https://yourdomain.com/webhook
WEBHOOK_SECRET=your_webhook_secret
```

## Troubleshooting

### Servers Not Running
- Check if ports 3000 and 3001 are available
- Run `npm start` in the `helper/` directory
- Check console for error messages

### Bitcoin Transaction Fails
- Ensure you're using testnet WIF keys
- Check if the address is valid
- Verify sufficient testnet balance

### Razorpay Payout Fails
- Check if Razorpay server is running
- Verify UPI ID format (user@bank)
- Check admin panel for error details

## Next Steps

1. **Test the complete flow**: UPI scan → payment → Bitcoin deduction
2. **Test cash-out**: Convert BTC to real Bitcoin
3. **Test Razorpay**: Send INR to vendors
4. **Check transactions**: View all recorded transactions
5. **Monitor servers**: Use status indicators to ensure servers are running

The app now has full integration with both helper servers! 🚀


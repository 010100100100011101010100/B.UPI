// razorpay-server.js
// Razorpay payout helper for B.UPI demo (hardened & demo-friendly)

const express = require('express');
const axios = require('axios');
const crypto = require('crypto');
const { v4: uuidv4 } = require('uuid');
const fetch = require('node-fetch'); // ensure installed
const cors=require('cors');

const app = express();
app.use(cors({
  origin:true,
  methods:['GET','POST','OPTIONS'],
  allowedHeaders:['Content-Type', 'X-Razorpay-Signature', 'Accept']
}));
app.options('*',cors());
app.use(express.json({ limit: '1mb' }));
app.use(express.static('public')); // admin page served inline


// Config
const PORT = process.env.PORT || 3001;
const RAZORPAY_KEY_ID = process.env.RAZORPAY_KEY_ID || 'rzp_test_demo_key';
const RAZORPAY_KEY_SECRET = process.env.RAZORPAY_KEY_SECRET || 'demo_secret';
const RAZORPAY_BASE_URL = 'https://api.razorpay.com/v1';

// Fixed payout sender account (B.UPI demo account)
const PAYOUT_SENDER = {
  accountNumber: process.env.SENDER_ACCOUNT || '1234567890',
  ifsc: process.env.SENDER_IFSC || 'HDFC0001234',
  name: process.env.SENDER_NAME || 'B.UPI Demo Account',
  contact: process.env.SENDER_CONTACT || '+919876543210',
  email: process.env.SENDER_EMAIL || 'demo@bupi.com'
};

// Webhook state
let webhookStates = {
  enabled: true,
  lastPayoutId: null,
  lastWebhookTime: null,
  webhookUrl: process.env.WEBHOOK_URL || 'http://localhost:3000/razorpay-webhook', // typical backend webhook endpoint
  secret: process.env.WEBHOOK_SECRET || 'bupi_demo_secret_123'
};

// HMAC helpers
function generateSignature(bodyStr, secret) {
  return crypto.createHmac('sha256', secret).update(bodyStr).digest('hex');
}

function verifyWebhookSignature(bodyStr, signature, secret) {
  if (!signature) return false;
  try {
    const expected = generateSignature(bodyStr, secret);
    // Make Buffers for timingSafeEqual; they must be same length
    const sigBuf = Buffer.from(signature, 'hex');
    const expBuf = Buffer.from(expected, 'hex');
    if (sigBuf.length !== expBuf.length) {
      return false;
    }
    return crypto.timingSafeEqual(sigBuf, expBuf);
  } catch (e) {
    return false;
  }
}

// Razorpay API wrapper
async function razorpayRequest(method, endpoint, data = null) {
  const auth = Buffer.from(`${RAZORPAY_KEY_ID}:${RAZORPAY_KEY_SECRET}`).toString('base64');
  const config = {
    method,
    url: `${RAZORPAY_BASE_URL}${endpoint}`,
    headers: {
      'Authorization': `Basic ${auth}`,
      'Content-Type': 'application/json'
    },
    timeout: 10000
  };
  if (data) config.data = data;
  try {
    const resp = await axios(config);
    return { success: true, data: resp.data };
  } catch (err) {
    return { success: false, error: err.response?.data || { message: err.message } };
  }
}

// POST /payout - create payout. Body: { upiId, amount: number (INR), purpose?, notes? }
// Implementation: convert INR -> paise; demo mode simulates queued -> processed (webhook after 2s).
app.post('/payout', async (req, res) => {
  try {
    const { upiId, amount, purpose = 'B.UPI Vendor Payment', notes } = req.body || {};

    if (!upiId || typeof amount !== 'number' || amount <= 0) {
      return res.status(400).json({ error: 'Missing or invalid upiId/amount (INR)' });
    }

    // basic UPI validation
    if (!upiId.includes('@') || upiId.length < 5) {
      return res.status(400).json({ error: 'Invalid UPI ID format' });
    }

    const payoutData = {
      account_number: PAYOUT_SENDER.accountNumber,
      fund_account: {
        account_type: 'vpa',
        vpa: { address: upiId },
        contact: {
          name: `Vendor ${upiId.split('@')[0]}`,
          email: `vendor${Date.now()}@example.com`,
          contact: '+919999999999',
          type: 'vendor'
        }
      },
      amount: Math.round(amount * 100), // paise
      currency: 'INR',
      mode: 'UPI',
      purpose,
      queue_if_low_balance: true,
      reference_id: `bupi_${Date.now()}_${uuidv4().slice(0,8)}`,
      narration: notes || `B.UPI payment to ${upiId}`
    };

    console.log('PAYOUT request:', payoutData);

    // Demo mode (no real Razorpay keys) -> simulate
    if (RAZORPAY_KEY_ID === 'rzp_test_demo_key') {
      const simulated = {
        id: `pout_${uuidv4().slice(0,14)}`,
        entity: 'payout',
        fund_account_id: `fa_${uuidv4().slice(0,12)}`,
        amount: payoutData.amount,
        currency: 'INR',
        fees: 0,
        tax: 0,
        status: 'queued',
        utr: null,
        mode: 'UPI',
        purpose,
        reference_id: payoutData.reference_id,
        narration: payoutData.narration,
        created_at: Math.floor(Date.now() / 1000),
        updated_at: Math.floor(Date.now() / 1000)
      };

      webhookStates.lastPayoutId = simulated.id;
      webhookStates.lastWebhookTime = new Date().toISOString();

      // automatically simulate webhook after short delay
      if (webhookStates.enabled) {
        setTimeout(() => simulateWebhook(simulated), 2000);
      }

      return res.json({
        payoutId: simulated.id,
        status: simulated.status,
        amountINR: amount,
        upiId,
        createdAt: new Date(simulated.created_at * 1000).toISOString(),
        referenceId: simulated.reference_id,
        mode: 'demo'
      });
    }

    // Production call to Razorpay
    const result = await razorpayRequest('POST', '/payouts', payoutData);
    if (!result.success) {
      return res.status(500).json({ error: 'Razorpay error', details: result.error });
    }

    webhookStates.lastPayoutId = result.data.id;
    webhookStates.lastWebhookTime = new Date().toISOString();

    return res.json({
      payoutId: result.data.id,
      status: result.data.status,
      amountINR: amount,
      upiId,
      createdAt: new Date(result.data.created_at * 1000).toISOString(),
      referenceId: result.data.reference_id
    });

  } catch (err) {
    console.error('Payout handler error', err);
    return res.status(500).json({ error: 'Internal error', details: err.message });
  }
});

// GET /payout/:id -> fetch status (demo or via Razorpay)
app.get('/payout/:id', async (req, res) => {
  try {
    const id = req.params.id;
    if (RAZORPAY_KEY_ID === 'rzp_test_demo_key') {
      return res.json({
        id,
        status: 'processed',
        amount: 10000,
        currency: 'INR',
        utr: `UTR${Date.now()}`,
        created_at: Math.floor(Date.now() / 1000),
        updated_at: Math.floor(Date.now() / 1000)
      });
    }
    const result = await razorpayRequest('GET', `/payouts/${id}`);
    if (!result.success) return res.status(404).json({ error: 'Not found', details: result.error });
    return res.json(result.data);
  } catch (err) {
    return res.status(500).json({ error: 'Internal error', details: err.message });
  }
});

// Webhook endpoint (Razorpay -> you). For demo, this will be called by simulateWebhook.
app.post('/webhook', async (req, res) => {
  try {
    const signature = req.headers['x-razorpay-signature'];
    const bodyStr = JSON.stringify(req.body || {});
    if (!verifyWebhookSignature(bodyStr, signature, webhookStates.secret)) {
      console.warn('Invalid webhook signature');
      return res.status(400).json({ error: 'Invalid signature' });
    }
    const event = req.body;
    console.log('Received webhook event:', event.event, 'payout:', event.payload?.payout?.id);
    // In production, you'd forward this to your backend or update DB here.
    return res.json({ ok: true });
  } catch (err) {
    console.error('Webhook processing error', err);
    return res.status(500).json({ error: 'Webhook processing failed' });
  }
});

// Simulate sending webhook (demo)
// Simulate sending webhook (demo) - use axios to avoid fetch issues
async function simulateWebhook(payout) {
  try {
    const payload = {
      event: 'payout.processed',
      account_id: 'acc_demo',
      created_at: Math.floor(Date.now() / 1000),
      contains: ['payout'],
      payload: {
        payout: {
          ...payout,
          status: 'processed',
          utr: `UTR${Date.now()}`,
          updated_at: Math.floor(Date.now() / 1000)
        }
      }
    };

    const body = JSON.stringify(payload);
    const signature = generateSignature(body, webhookStates.secret);

    if (!webhookStates.webhookUrl) {
      console.log('No webhook URL configured; skipping simulated POST');
      return;
    }

    // Use axios to POST the webhook
    const resp = await axios.post(webhookStates.webhookUrl, payload, {
      headers: {
        'Content-Type': 'application/json',
        'X-Razorpay-Signature': signature
      },
      timeout: 8000
    });

    console.log('Simulated webhook posted for payout', payout.id, '-> status', resp.status);
  } catch (err) {
    console.error('Simulate webhook failed', err && (err.message || err.toString()));
  }
}


// Admin page and endpoints (unchanged)
app.get('/admin', (req, res) => {
  res.send(`<!doctype html><html><head><meta charset="utf-8"><title>B.UPI Razorpay Admin</title></head><body>
  <h1>B.UPI Razorpay Admin</h1>
  <p>Sender: ${PAYOUT_SENDER.name} (${PAYOUT_SENDER.accountNumber})</p>
  <p>Webhook URL: ${webhookStates.webhookUrl}</p>
  <p>To test: POST /payout { upiId, amount }</p>
  <hr/>
  <form onsubmit="testPayout(event)">
    UPI: <input id="upi" value="test@paytm"/><br/>
    Amount (INR): <input id="amt" value="10"/><br/>
    <button>Send Test Payout</button>
  </form>
  <script>
    async function testPayout(e) {
      e.preventDefault();
      const upi = document.getElementById('upi').value;
      const amount = parseFloat(document.getElementById('amt').value);
      const r = await fetch('/payout',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({upiId:upi,amount})});
      const j = await r.json();
      alert(JSON.stringify(j));
    }
  </script>
  </body></html>`);
});

// Basic health
app.get('/', (req, res) => res.json({ service: 'B.UPI Razorpay helper', mode: RAZORPAY_KEY_ID === 'rzp_test_demo_key' ? 'demo' : 'prod' }));

app.listen(PORT, () => {
  console.log(`B.UPI Razorpay helper listening on :${PORT} (admin: /admin)`);
});

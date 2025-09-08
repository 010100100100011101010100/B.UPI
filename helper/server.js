// server.js
// Minimal Node helper: call Stacks admin-withdraw + sign & broadcast a Bitcoin tx.
// NOTE: Defaults to TESTNET. Do NOT use mainnet keys unless STACKS_NETWORK=mainnet.

require('dotenv').config();
const express = require('express');
const axios = require('axios');
const bitcoin = require('bitcoinjs-lib');
const cors = require('cors');

// ECPair now lives in its own package
const { ECPairFactory } = require('ecpair');
const ecc = require('tiny-secp256k1');
const ECPair = ECPairFactory(ecc);

const app = express();
app.use(express.json({ limit: '1mb' }));
app.use(cors({ origin: true, methods: ['GET', 'POST', 'OPTIONS'], allowedHeaders: ['Content-Type', 'Accept'] }));
app.options('*', cors());

// -----------------------------
// Config
// -----------------------------
const PORT = process.env.PORT || 3000;
const STACKS_NETWORK = (process.env.STACKS_NETWORK || 'testnet').toLowerCase();

const NETWORK = STACKS_NETWORK === 'mainnet'
  ? bitcoin.networks.bitcoin
  : bitcoin.networks.testnet;

const DEFAULT_FEE_RATE = parseInt(process.env.FEE_RATE || '10', 10); // sats/vB
const BTC_WIF = process.env.BTC_WIF;

// Expect pure address + pure name (no ".clar", no ".name" in address)
const STACKS_CONTRACT_ADDRESS_RAW = process.env.STACKS_CONTRACT_ADDRESS || '';
const STACKS_CONTRACT_NAME_RAW = process.env.STACKS_CONTRACT_NAME || '';
const DEMO_USER_PRINCIPAL_RAW = process.env.DEMO_USER_PRINCIPAL || '';

let OWNER_PRIV = process.env.STACKS_OWNER_PRIVATE_KEY; // hex (may start with 0x)
const OWNER_MNEMONIC = process.env.STACKS_OWNER_MNEMONIC; // optional mnemonic
const OWNER_ACCOUNT_INDEX = parseInt(process.env.STACKS_OWNER_ACCOUNT_INDEX || '0', 10);

// -----------------------------
// Clean up common .env mistakes (tolerant)
// -----------------------------
function resolveContractEnv() {
  let addr = (STACKS_CONTRACT_ADDRESS_RAW || '').trim();
  let name = (STACKS_CONTRACT_NAME_RAW || '').trim();

  // If address accidentally includes ".contract", split it
  if (addr.includes('.')) {
    const [a, n] = addr.split('.');
    if (!name) name = n;
    addr = a;
  }
  // If name ends with ".clar", strip it
  if (name.toLowerCase().endsWith('.clar')) name = name.slice(0, -5);

  return { addr, name };
}

// -----------------------------
// Stacks v6/v7 network resolver
// -----------------------------
async function getStacksNetwork() {
  const netlib = await import('@stacks/network');

  // v7+ API
  if (typeof netlib.networkFromName === 'function') {
    return netlib.networkFromName(
      STACKS_NETWORK === 'mainnet' ? 'mainnet' : 'testnet'
    );
  }

  // v6 fallback (constructors)
  if (netlib.StacksMainnet && netlib.StacksTestnet) {
    return STACKS_NETWORK === 'mainnet'
      ? new netlib.StacksMainnet()
      : new netlib.StacksTestnet();
  }

  throw new Error('Cannot resolve Stacks network from @stacks/network (unexpected version)');
}

// -----------------------------
// Stacks v6/v7 broadcast resolver
// -----------------------------
async function broadcastStacksTx(transaction, network) {
  const txlib = await import('@stacks/transactions');

  // v7: broadcastTransaction({ transaction, network })
  if (txlib.broadcastTransaction && txlib.broadcastTransaction.length === 1) {
    return txlib.broadcastTransaction({ transaction, network });
  }

  // v6: broadcastTransaction(transaction, network)
  return txlib.broadcastTransaction(transaction, network);
}

// -----------------------------
// Owner key: direct hex or derive from mnemonic
// -----------------------------
async function getOwnerPriv() {
  // If hex key is provided, normalize and use it
  if (OWNER_PRIV) return OWNER_PRIV.replace(/^0x/i, '');

  // Else derive from mnemonic at runtime (demo-friendly)
  if (OWNER_MNEMONIC) {
    const walletSdk = await import('@stacks/wallet-sdk');
    const wallet = await walletSdk.generateWallet({ secretKey: OWNER_MNEMONIC, password: '' });
    const account = wallet.accounts[OWNER_ACCOUNT_INDEX];
    if (!account) throw new Error(`No account at index ${OWNER_ACCOUNT_INDEX} from mnemonic`);
    OWNER_PRIV = account.stxPrivateKey; // hex, usually ends with '01'
    return OWNER_PRIV.replace(/^0x/i, '');
  }

  throw new Error('Missing STACKS_OWNER_PRIVATE_KEY or STACKS_OWNER_MNEMONIC in .env');
}

// Blockstream REST base (auto by network; can be overridden via env)
const BLOCKSTREAM_BASE =
  process.env.BLOCKSTREAM_BASE ||
  (STACKS_NETWORK === 'mainnet'
    ? 'https://blockstream.info/api'
    : 'https://blockstream.info/testnet/api');

// -----------------------------
// c32 helpers (strict validation)
// -----------------------------
// Valid c32 alphabet (no I, L, O, U)
const C32_RE = /^(SP|ST|SM|SN)[0123456789ABCDEFGHJKMNPQRSTVWXYZ]{38,40}$/;

function normalizeStx(a) {
  return String(a || '').trim().toUpperCase();
}

function assertStacksAddress(addr, label) {
  const a = normalizeStx(addr);
  if (!a) throw new Error(`${label} missing`);
  const expectedPrefix = STACKS_NETWORK === 'mainnet' ? 'SP' : 'ST';
  if (!a.startsWith(expectedPrefix)) {
    throw new Error(`${label} must start with '${expectedPrefix}' for ${STACKS_NETWORK} (got: '${addr}')`);
  }
  if (!C32_RE.test(a)) {
    throw new Error(`${label} is not a valid c32-encoded Stacks address (got: '${addr}')`);
  }
  return a;
}

// -----------------------------
// BTC Helpers
// -----------------------------
function estimateTxVsize(numInputs, numOutputs) {
  return 10 + numInputs * 148 + numOutputs * 34;
}

async function fetchUtxos(address) {
  const url = `${BLOCKSTREAM_BASE}/address/${address}/utxo`;
  const res = await axios.get(url, { timeout: 8000 });
  return res.data;
}

async function fetchTxHex(txid) {
  const url = `${BLOCKSTREAM_BASE}/tx/${txid}/hex`;
  const res = await axios.get(url, { timeout: 8000 });
  return res.data;
}

async function broadcastHex(rawHex) {
  const url = `${BLOCKSTREAM_BASE}/tx`;
  const res = await axios.post(url, rawHex, {
    headers: { 'Content-Type': 'text/plain' },
    timeout: 15000,
  });
  return res.data;
}

function selectUtxos(utxos, targetSats) {
  const sorted = utxos.slice().sort((a, b) => b.value - a.value);
  const chosen = [];
  let sum = 0;
  for (const u of sorted) {
    chosen.push(u);
    sum += u.value;
    if (sum >= targetSats) break;
  }
  return { chosen, sum };
}

function isValidBitcoinAddress(addr) {
  const a = String(addr || '').trim();
  if (!a) return false;
  const reTestnet = /^(tb1|bcrt1|[mn2])[a-zA-HJ-NP-Z0-9]{20,}$/i;
  const reMainnet = /^(bc1|[13])[a-zA-HJ-NP-Z0-9]{20,}$/i;
  return STACKS_NETWORK === 'mainnet' ? reMainnet.test(a) : reTestnet.test(a);
}

// Wrap ECPair as a Signer that always returns Buffer (fixes Uint8Array vs Buffer)
function makeSignerFromKeyPair(keyPair) {
  return {
    publicKey: Buffer.from(keyPair.publicKey),
    sign: (hash) => Buffer.from(keyPair.sign(hash)), // force Buffer
  };
}

// ---- PSBT signature validator (bitcoinjs-lib expects this when using custom signer)
function makePsbtValidator() {
  return (pubkey, msgHash, signature) => {
    try {
      const pkBuf = Buffer.isBuffer(pubkey) ? pubkey : Buffer.from(pubkey);
      const sigBuf = Buffer.isBuffer(signature) ? signature : Buffer.from(signature);
      const kp = ECPair.fromPublicKey(pkBuf);
      return kp.verify(msgHash, sigBuf);
    } catch (_) {
      return false;
    }
  };
}

// Derive treasury P2WPKH address from BTC_WIF
function getTreasuryAddress() {
  if (!BTC_WIF) throw new Error('BTC_WIF missing in env');
  const keyPair = ECPair.fromWIF(BTC_WIF, NETWORK);
  const { address } = bitcoin.payments.p2wpkh({
    pubkey: Buffer.from(keyPair.publicKey),
    network: NETWORK,
  });
  if (!address) throw new Error('Failed to derive treasury address from BTC_WIF');
  return address;
}

// Build, sign, and broadcast a BTC tx from treasury to 'toAddress'
async function sendBitcoinInternal(toAddress, amountSats, feeRateOverride) {
  if (!BTC_WIF) throw new Error('BTC_WIF missing in env');
  if (!isValidBitcoinAddress(toAddress)) throw new Error('Invalid Bitcoin address');
  const amount = Number(amountSats);
  if (!Number.isFinite(amount) || amount <= 0) throw new Error('amountSats must be > 0');

  const feeRate = Number.isInteger(feeRateOverride) ? feeRateOverride : DEFAULT_FEE_RATE;

  const keyPair = ECPair.fromWIF(BTC_WIF, NETWORK);
  const signer = makeSignerFromKeyPair(keyPair);
  const fromAddress = getTreasuryAddress();

  const utxos = await fetchUtxos(fromAddress);
  if (!Array.isArray(utxos) || utxos.length === 0) {
    throw new Error('No UTXOs for treasury (fund your wallet)');
  }

  const { chosen, sum } = selectUtxos(utxos, amount);
  if (!chosen.length) throw new Error('Insufficient funds (selection failed)');

  const vsize = estimateTxVsize(chosen.length, 2);
  const fee = feeRate * vsize;
  if (sum < amount + fee) {
    throw new Error(`Insufficient funds for amount+fee (sum=${sum}, need=${amount + fee})`);
  }

  const psbt = new bitcoin.Psbt({ network: NETWORK });
  for (const u of chosen) {
    const utxoTxHex = await fetchTxHex(u.txid);
    psbt.addInput({ hash: u.txid, index: u.vout, nonWitnessUtxo: Buffer.from(utxoTxHex, 'hex') });
  }

  const DUST_THRESHOLD = 600;
  const change = sum - amount - fee;
  psbt.addOutput({ address: toAddress, value: amount });
  if (change >= DUST_THRESHOLD) psbt.addOutput({ address: fromAddress, value: change });

  for (let i = 0; i < chosen.length; i++) psbt.signInput(i, signer);
  psbt.validateSignaturesOfAllInputs(makePsbtValidator());
  psbt.finalizeAllInputs();

  const txHex = psbt.extractTransaction().toHex();
  const txid = await broadcastHex(txHex);
  return { txid, rawHex: txHex, feeSats: fee, usedUtxos: chosen, changeSats: change, fromAddress };
}

// -----------------------------
// Stacks: contract call
// -----------------------------
async function stacksAdminWithdraw({ userPrincipal, amountU, btcAddress }) {
  const { addr: CONTRACT_ADDR_RAW, name: CONTRACT_NAME } = resolveContractEnv();
  if (!CONTRACT_ADDR_RAW || !CONTRACT_NAME) {
    throw new Error('Stacks env vars missing (STACKS_CONTRACT_ADDRESS/NAME)');
  }

  // Strictly validate c32 + network prefix for both addresses
  const contractAddr = assertStacksAddress(CONTRACT_ADDR_RAW, 'STACKS_CONTRACT_ADDRESS');
  const userAddr = assertStacksAddress(userPrincipal, 'DEMO_USER_PRINCIPAL');

  const txlib = await import('@stacks/transactions');
  const network = await getStacksNetwork();
  const senderKey = await getOwnerPriv(); // derived or provided hex

  const tx = await txlib.makeContractCall({
    contractAddress: contractAddr,
    contractName: CONTRACT_NAME,
    functionName: 'admin-withdraw',
    functionArgs: [
      txlib.standardPrincipalCV(userAddr),
      txlib.uintCV(BigInt(String(amountU))),
      txlib.bufferCVFromString(btcAddress),
    ],
    senderKey,
    network,
    anchorMode: txlib.AnchorMode.Any,
    validateWithAbi: true,
  });

  const result = await broadcastStacksTx(tx, network);
  if (result && result.error) {
    throw new Error(`Stacks broadcast failed: ${JSON.stringify(result)}`);
  }
  return typeof result === 'string' ? result : result?.txid || null;
}

// -----------------------------
// Routes
// -----------------------------

// POST /send  (client-supplied WIF; testing only)
app.post('/send', async (req, res) => {
  try {
    const { wif, toAddress, amountSats, feeRate } = req.body || {};
    if (!wif || !toAddress || !amountSats) {
      return res.status(400).json({ error: 'Missing required fields: wif, toAddress, amountSats' });
    }
    const keyPair = ECPair.fromWIF(wif, NETWORK);
    const signer = makeSignerFromKeyPair(keyPair);

    const { address: fromAddress } = bitcoin.payments.p2wpkh({
      pubkey: Buffer.from(keyPair.publicKey),
      network: NETWORK,
    });
    if (!fromAddress) return res.status(500).json({ error: 'Failed to derive from address' });

    const useFeeRate = Number.isInteger(feeRate) ? feeRate : DEFAULT_FEE_RATE;
    const utxos = await fetchUtxos(fromAddress);
    if (!Array.isArray(utxos) || utxos.length === 0) {
      return res.status(400).json({ error: 'No UTXOs found for fromAddress' });
    }

    const amount = Number(amountSats);
    const { chosen, sum } = selectUtxos(utxos, amount);
    if (!chosen.length) return res.status(400).json({ error: 'Insufficient funds (no utxo selection possible)' });

    const vsize = estimateTxVsize(chosen.length, 2);
    const estimatedFee = useFeeRate * vsize;
    if (sum < amount + estimatedFee) {
      return res.status(400).json({ error: 'Insufficient funds for amount+fee', sum, amountSats: amount, estimatedFee });
    }

    const psbt = new bitcoin.Psbt({ network: NETWORK });
    for (const u of chosen) {
      const utxoTxHex = await fetchTxHex(u.txid);
      psbt.addInput({ hash: u.txid, index: u.vout, nonWitnessUtxo: Buffer.from(utxoTxHex, 'hex') });
    }

    const DUST_THRESHOLD = 600;
    const change = sum - amount - estimatedFee;
    psbt.addOutput({ address: toAddress, value: amount });
    if (change >= DUST_THRESHOLD) psbt.addOutput({ address: fromAddress, value: change });

    for (let i = 0; i < chosen.length; i++) psbt.signInput(i, signer);
    psbt.validateSignaturesOfAllInputs(makePsbtValidator());
    psbt.finalizeAllInputs();

    const txHex = psbt.extractTransaction().toHex();
    const txid = await broadcastHex(txHex);
    return res.json({ txid, rawHex: txHex, feeSats: estimatedFee, usedUtxos: chosen, changeSats: change });
  } catch (err) {
    console.error('send error', err?.toString?.());
    const message = err?.response?.data || err?.message || String(err);
    return res.status(500).json({ error: 'broadcast_failed', details: message });
  }
});

// GET /utxos/:address
app.get('/utxos/:address', async (req, res) => {
  try {
    const address = req.params.address;
    const utxos = await fetchUtxos(address);
    return res.json({ ok: true, utxos });
  } catch (err) {
    console.error('utxos error', err?.toString?.());
    return res.status(500).json({ ok: false, error: err?.message || 'utxos_failed' });
  }
});

// GET /balance/:address
app.get('/balance/:address', async (req, res) => {
  try {
    const address = req.params.address;
    const utxos = await fetchUtxos(address);
    const balanceSats = (utxos || []).reduce((acc, u) => acc + (u.value || 0), 0);
    return res.json({ ok: true, address, balanceSats, utxoCount: (utxos || []).length });
  } catch (err) {
    console.error('balance error', err?.toString?.());
    return res.status(500).json({ ok: false, error: err?.message || 'balance_failed' });
  }
});

// POST /cashout
// body: { amountSats: number|string, btcAddress: string }
app.post('/cashout', async (req, res) => {
  try {
    const { amountSats, btcAddress } = req.body || {};
    if (!amountSats || !btcAddress) {
      return res.status(400).json({ error: 'Missing amountSats, btcAddress' });
    }

    const { addr: CONTRACT_ADDR, name: CONTRACT_NAME } = resolveContractEnv();
    if (!CONTRACT_ADDR || !CONTRACT_NAME) {
      return res.status(500).json({ error: 'Server misconfigured: STACKS_CONTRACT_ADDRESS/NAME missing' });
    }

    const DEMO_USER_PRINCIPAL = normalizeStx(DEMO_USER_PRINCIPAL_RAW);
    try {
      assertStacksAddress(DEMO_USER_PRINCIPAL, 'DEMO_USER_PRINCIPAL');
      assertStacksAddress(CONTRACT_ADDR, 'STACKS_CONTRACT_ADDRESS');
    } catch (e) {
      return res.status(500).json({ error: 'Server misconfigured', details: e.message });
    }

    if (!isValidBitcoinAddress(btcAddress)) {
      return res.status(400).json({ error: `Invalid Bitcoin ${STACKS_NETWORK} address` });
    }

    const amt = BigInt(String(amountSats));
    if (amt <= 0n) return res.status(400).json({ error: 'amountSats must be > 0' });

    // 1) Debit internal balance on Stacks (admin-withdraw)
    const stacksTxId = await stacksAdminWithdraw({
      userPrincipal: DEMO_USER_PRINCIPAL,
      amountU: amt.toString(),
      btcAddress,
    });

    // 2) Demo: immediately pay BTC (in prod, confirm Stacks tx first)
    const btc = await sendBitcoinInternal(btcAddress, Number(amt));

    return res.json({
      ok: true,
      stacksTxId,
      btcTxId: btc.txid,
      feeSats: btc.feeSats,
      changeSats: btc.changeSats,
    });
  } catch (err) {
    console.error('cashout error', err?.toString?.());
    const message = err?.response?.data || err?.message || String(err);
    return res.status(500).json({ ok: false, error: 'cashout_failed', details: message });
  }
});

// GET /treasury -> returns the treasury address to fund
app.get('/treasury', (req, res) => {
  try {
    const address = getTreasuryAddress();
    res.json({ ok: true, network: STACKS_NETWORK, address });
  } catch (e) {
    res.status(500).json({ ok: false, error: e.message || 'treasury_failed' });
  }
});

// Health
app.get('/', (req, res) => res.json({ service: 'btc-broadcaster', network: STACKS_NETWORK, ok: true }));

app.listen(PORT, () => {
  console.log(`BTC helper listening on :${PORT}  (Blockstream ${STACKS_NETWORK} API: ${BLOCKSTREAM_BASE})`);
});

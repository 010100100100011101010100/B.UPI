// generate_testnet_wif.js
const bitcoin = require('bitcoinjs-lib');
const { ECPairFactory } = require('ecpair');
const ecc = require('tiny-secp256k1');
const ECPair = ECPairFactory(ecc);

// 1) random testnet keypair
const keyPair = ECPair.makeRandom({ network: bitcoin.networks.testnet });

// 2) WIF (put this into BTC_WIF in your .env)
const wif = keyPair.toWIF();

// 3) Derive native SegWit (P2WPKH) address (tb1...)
const { address } = bitcoin.payments.p2wpkh({
  pubkey: Buffer.from(keyPair.publicKey), // <-- ensure Buffer, not Uint8Array
  network: bitcoin.networks.testnet,
});

console.log('Testnet WIF:', wif);
console.log('Treasury Address (fund this):', address);

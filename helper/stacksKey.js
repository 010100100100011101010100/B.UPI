// stacksKey.js
// Derive STACKS_OWNER_PRIVATE_KEY (hex) + addresses from your 24-word mnemonic

const { generateWallet } = require('@stacks/wallet-sdk');

(async () => {
  // Use dynamic import so we can access ESM exports reliably
  const tx = await import('@stacks/transactions');
  const { getAddressFromPrivateKey, TransactionVersion } = tx;

  const mnemonic = process.argv.slice(2).join(' ');
  if (!mnemonic) {
    console.error('Usage: node stacksKey.js "<24-word mnemonic>"');
    process.exit(1);
  }

  // Derive wallet, take account 0 (change index if needed)
  const wallet = await generateWallet({ secretKey: mnemonic, password: '' });
  const account = wallet.accounts[0];

  // Hex private key (usually ends with '01')
  const priv = account.stxPrivateKey;

  // Addresses
  const testnetAddr = getAddressFromPrivateKey(priv, TransactionVersion.Testnet);
  const mainnetAddr = getAddressFromPrivateKey(priv, TransactionVersion.Mainnet);

  console.log('STACKS_OWNER_PRIVATE_KEY=', priv);
  console.log('Testnet address         =', testnetAddr);
  console.log('Mainnet address         =', mainnetAddr);
})().catch((e) => {
  console.error('Derivation failed:', e?.message || e);
  process.exit(1);
});

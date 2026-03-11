import { network } from "hardhat";

const {ethers} = await network.connect();

async function main() {

  const wethAddress = "0x7b79995e5f793A07Bc00c21412e50Ecae098E7f9";
  const usdtAddress = "0x7169D38820dfd117C3FA1f22a697dBA58d90BA06";

  const wethABI = [
  {
    "inputs": [
      { "internalType": "address", "name": "guy", "type": "address" },
      { "internalType": "uint256", "name": "wad", "type": "uint256" }
    ],
    "name": "approve",
    "outputs": [
      { "internalType": "bool", "name": "", "type": "bool" }
    ],
    "stateMutability": "nonpayable",
    "type": "function"
  }
];

    const usdtABI =   [{
    "constant": false,
    "inputs": [
      {
        "name": "_spender",
        "type": "address"
      },
      {
        "name": "_value",
        "type": "uint256"
      }
    ],
    "name": "approve",
    "outputs": [],
    "payable": false,
    "stateMutability": "nonpayable",
    "type": "function"
  }];

  const [signer] = await ethers.getSigners();

  console.log("SIGNER:", signer);

  const weth = new ethers.Contract(wethAddress, wethABI, signer)
  const usdt = new ethers.Contract(usdtAddress, usdtABI, signer);

  const spender = "0xb2931e610CeDC86f7856F9dDae5897823132d57d";
  const amount = 1000000n;

  const tx = await usdt.approve(spender, amount);

  console.log("tx:", tx.hash);

  await tx.wait();

  console.log("Approve confirmed ✅");
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
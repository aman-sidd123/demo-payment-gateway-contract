import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

export default buildModule("MockUDSTModule", (m) => {
  const mockUSDT = m.contract("MockUSDT");

  // m.call(paymentGateway, "incBy", [5n]);

  return { mockUSDT };
});

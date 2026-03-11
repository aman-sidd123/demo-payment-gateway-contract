import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

export default buildModule("PaymentGatewayModule", (m) => {
  const paymentGateway = m.contract("PaymentGateway",["0x7b79995e5f793A07Bc00c21412e50Ecae098E7f9","0x7169D38820dfd117C3FA1f22a697dBA58d90BA06"]);

  // m.call(paymentGateway, "incBy", [5n]);

  return { paymentGateway };
});

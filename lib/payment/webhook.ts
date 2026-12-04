import { createHash, timingSafeEqual } from "node:crypto";

export type PaymentNotification = Record<string, unknown> & {
  order_id: string;
  status_code: string;
  gross_amount: string;
  signature_key: string;
  transaction_status: string;
};

export function isPaymentNotification(value: unknown): value is PaymentNotification {
  if (!value || typeof value !== "object" || Array.isArray(value)) return false;
  const body = value as Record<string, unknown>;
  return ["order_id", "status_code", "gross_amount", "signature_key", "transaction_status"]
    .every((key) => typeof body[key] === "string" && (body[key] as string).length > 0);
}

export function verifyNotificationSignature(body: PaymentNotification, serverKey: string): boolean {
  if (!/^[a-f0-9]{128}$/i.test(body.signature_key)) return false;
  const expected = createHash("sha512")
    .update(body.order_id + body.status_code + body.gross_amount + serverKey)
    .digest();
  return timingSafeEqual(Buffer.from(body.signature_key, "hex"), expected);
}

export function mapPaymentStatus(body: PaymentNotification): "paid" | "expired" | "failed" | null {
  if (body.transaction_status === "settlement" || (body.transaction_status === "capture" && body.fraud_status === "accept")) return "paid";
  if (body.transaction_status === "expire") return "expired";
  if (body.transaction_status === "cancel" || body.transaction_status === "deny") return "failed";
  return null;
}

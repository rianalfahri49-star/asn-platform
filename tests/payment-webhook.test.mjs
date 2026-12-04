import { strict as assert } from "node:assert";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { isPaymentNotification, mapPaymentStatus, verifyNotificationSignature } from "../lib/payment/webhook.ts";

const key = "sandbox-test-key";
const notification = {
  order_id: "order-123",
  status_code: "200",
  gross_amount: "49000.00",
  transaction_status: "settlement",
  signature_key: createHash("sha512").update("order-12320049000.00" + key).digest("hex"),
};

test("accepts a valid signed notification and rejects tampering", () => {
  assert.equal(isPaymentNotification(notification), true);
  assert.equal(verifyNotificationSignature(notification, key), true);
  assert.equal(verifyNotificationSignature({ ...notification, gross_amount: "1.00" }, key), false);
  assert.equal(verifyNotificationSignature(notification, "wrong-key"), false);
});

test("rejects malformed bodies and signatures without throwing", () => {
  for (const body of [null, [], {}, { ...notification, order_id: 1 }, { ...notification, status_code: "" }]) {
    assert.equal(isPaymentNotification(body), false);
  }
  for (const signature of ["", "x".repeat(128), "é".repeat(128), "a".repeat(127)]) {
    assert.equal(verifyNotificationSignature({ ...notification, signature_key: signature }, key), false);
  }
});

test("only recognized payment states can change an order", () => {
  for (const [status, fraud, expected] of [
    ["settlement", undefined, "paid"], ["capture", "accept", "paid"],
    ["capture", "challenge", null], ["expire", undefined, "expired"],
    ["cancel", undefined, "failed"], ["deny", undefined, "failed"],
    ["pending", undefined, null], ["refund", undefined, null],
  ]) {
    assert.equal(mapPaymentStatus({ ...notification, transaction_status: status, fraud_status: fraud }), expected);
  }
});

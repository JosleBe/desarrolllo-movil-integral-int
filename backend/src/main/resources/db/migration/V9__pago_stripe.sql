-- HU-14: cobro con tarjeta por Stripe. Se guarda el PaymentIntent vigente de
-- la renta para reutilizarlo en reintentos y conciliar el webhook.
ALTER TABLE rentals ADD COLUMN payment_intent_id VARCHAR(64);
CREATE UNIQUE INDEX ux_rentals_payment_intent ON rentals (payment_intent_id)
    WHERE payment_intent_id IS NOT NULL;

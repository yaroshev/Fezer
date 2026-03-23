-- Per-box QR codes: each container can have its own QR for scanning.
-- unit_qr_codes: ["BOX-1-ABC", "BOX-2-DEF", ...] - one per box, same length as unit_quantities.

ALTER TABLE api.supplies
  ADD COLUMN IF NOT EXISTS unit_qr_codes jsonb;

COMMENT ON COLUMN api.supplies.unit_qr_codes IS 'Per-container QR codes. Same length as unit_quantities. Scan to use from specific box.';

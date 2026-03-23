-- Container type: boxes, bundles, pallets, etc. Used for "3/3 boxes" display.
-- When null, defaults to "boxes" in the app.

ALTER TABLE api.supplies
  ADD COLUMN IF NOT EXISTS container_unit text;

COMMENT ON COLUMN api.supplies.container_unit IS 'Container type for compartment display: boxes, bundles, pallets, rolls, bags, crates, or custom.';

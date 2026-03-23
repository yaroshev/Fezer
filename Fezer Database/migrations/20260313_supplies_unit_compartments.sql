-- Supplies compartments: track inventory as N containers (boxes, bundles, pallets) with per-container capacity.
-- unit_quantities: per-container remaining counts [37, 16, 25] = box1 37 left, box2 16, box3 25. Enables independent usage (box1 75%, box2 33%).

ALTER TABLE api.supplies
  ADD COLUMN IF NOT EXISTS unit_count integer,
  ADD COLUMN IF NOT EXISTS unit_capacity integer,
  ADD COLUMN IF NOT EXISTS unit_quantities jsonb;

COMMENT ON COLUMN api.supplies.unit_count IS 'Total containers (e.g. 10 boxes, 5 pallets)';
COMMENT ON COLUMN api.supplies.unit_capacity IS 'Pieces per container when full (e.g. 50 nails per box)';
COMMENT ON COLUMN api.supplies.unit_quantities IS 'Per-container remaining: [37, 16, 25]. When set, each box tracked independently. quantity = sum.';

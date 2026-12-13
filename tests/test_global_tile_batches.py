import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("batch_builder", ROOT / "tools/geodata/build_global_tile_batches.py")
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)

class GlobalTileBatchTests(unittest.TestCase):
    def test_6480000_cells_are_partitioned_into_256_batches(self):
        manifest = MODULE.build_manifest(256)
        self.assertEqual(manifest["grid"]["total_tiles"], 6_480_000)
        self.assertEqual(manifest["full_batches"], 25_312)
        self.assertEqual(manifest["batch_count"], 25_313)
        self.assertEqual(manifest["last_batch_size"], 128)

    def test_batches_are_contiguous_and_cover_first_and_last_cells(self):
        first = MODULE.get_batch(0)
        middle = MODULE.get_batch(1)
        last = MODULE.get_batch(25_312)
        self.assertEqual(first["tiles"][0]["index"], 0)
        self.assertEqual(first["tiles"][-1]["index"], 255)
        self.assertEqual(middle["tiles"][0]["index"], 256)
        self.assertEqual(last["tiles"][0]["index"], 6_479_872)
        self.assertEqual(last["tiles"][-1]["index"], 6_479_999)
        self.assertEqual(last["batch_size"], 128)

    def test_world_bounds_are_correct(self):
        first = MODULE.tile_record(0)
        last = MODULE.tile_record(6_479_999)
        self.assertEqual(first["bbox"], [-180.0, -90.0, -179.9, -89.9])
        self.assertEqual(last["bbox"], [179.9, 89.9, 180.0, 90.0])

if __name__ == "__main__":
    unittest.main()
